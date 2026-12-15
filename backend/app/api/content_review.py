"""AD02 — Admin-only Activity Content Review and Publishing workflow.

Drafts are created, reviewed/approved with recorded reviewer + note, and only then
published as an immutable content_version. Earlier built-in and published versions stay
intact so in-progress ActivityRuns resume on the exact version they started with.
"""

from copy import deepcopy
from datetime import UTC, datetime
from typing import Literal, cast
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.auth.access import Principal
from app.auth.admin import lock_admin_accounts
from app.auth.deps import require_roles
from app.catalog.manifests import CURRENT_CONTENT_VERSIONS, MANIFESTS, get_manifest
from app.db import get_db
from app.models import ActivityContentVersion, User
from app.schemas.content_review import (
    APPROVED_LOCALES,
    ContentApproveIn,
    ContentDraftCreateIn,
    ContentVersionOut,
)

router = APIRouter(tags=["content-review"])
admin_only = require_roles("admin")


def _has_approved_locales(locales: list[str]) -> bool:
    return all(loc in APPROVED_LOCALES for loc in locales) and {
        loc.replace("_", "-") for loc in locales
    } == {"en", "ur", "ur-Latn"}


def _has_assets(activity: str, assets: dict[str, object]) -> bool:
    # Clients ship bundled assets. Validate required keys and actual bundled
    # audio paths instead of accepting a non-empty object as proof of readiness.
    if activity not in CURRENT_CONTENT_VERSIONS:
        return False
    baseline = MANIFESTS[activity, CURRENT_CONTENT_VERSIONS[activity]]["assets"]
    if not all(assets.get(k) for k in baseline):
        return False
    if activity == "which_word":
        pairs = assets["pairs"]
        return isinstance(pairs, list) and all(pair in baseline["pairs"] for pair in pairs)
    return all(assets[k] == v for k, v in baseline.items())


def _user_names(db: Session, ids: set[UUID]) -> dict[UUID, str | None]:
    if not ids:
        return {}
    rows = db.execute(select(User.id, User.name).where(User.id.in_(ids))).all()
    return dict(rows)


def _db_row_to_out(row: ActivityContentVersion, names: dict[UUID, str | None]) -> ContentVersionOut:
    ok_locales = _has_approved_locales(row.locales)
    ok_assets = _has_assets(row.activity, row.assets)
    status = cast(Literal["draft", "approved", "published"], row.status)
    return ContentVersionOut(
        id=row.id,
        source="database",
        activity=row.activity,
        activity_version=row.activity_version,
        content_version=row.content_version,
        status=status,
        locales=deepcopy(row.locales),
        timing=deepcopy(row.timing),
        assets=deepcopy(row.assets),
        has_approved_locales=ok_locales,
        has_assets=ok_assets,
        ready_to_publish=(
            status == "approved" and row.approved_at is not None and ok_locales and ok_assets
        ),
        created_at=row.created_at,
        approved_by=row.approved_by,
        approved_by_name=names.get(row.approved_by) if row.approved_by else None,
        approved_at=row.approved_at,
        approval_note=row.approval_note,
        published_by=row.published_by,
        published_by_name=names.get(row.published_by) if row.published_by else None,
        published_at=row.published_at,
    )


@router.get("/admin/content-versions", response_model=list[ContentVersionOut])
def list_content_versions(
    activity: str | None = None,
    status: Literal["draft", "approved", "published"] | None = None,
    _principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
) -> list[ContentVersionOut]:
    """List database draft/approved/published versions alongside built-in immutable versions."""
    query = select(ActivityContentVersion)
    if activity is not None:
        query = query.where(ActivityContentVersion.activity == activity)
    if status is not None:
        query = query.where(ActivityContentVersion.status == status)
    db_rows = list(
        db.scalars(
            query.order_by(
                ActivityContentVersion.created_at.desc(),
                ActivityContentVersion.id,
            )
        ).all()
    )
    user_ids: set[UUID] = set()
    for row in db_rows:
        if row.approved_by is not None:
            user_ids.add(row.approved_by)
        if row.published_by is not None:
            user_ids.add(row.published_by)
    names = _user_names(db, user_ids)

    items = [_db_row_to_out(row, names) for row in db_rows]
    db_keys = {(row.activity, row.content_version) for row in db_rows}

    if status in (None, "published"):
        for (act, ver), raw in MANIFESTS.items():
            if activity is not None and act != activity:
                continue
            if (act, ver) in db_keys:
                continue
            locales = list(raw.get("locales", []))
            assets = dict(raw.get("assets", {}))
            items.append(
                ContentVersionOut(
                    id=None,
                    source="builtin",
                    activity=act,
                    activity_version=str(raw["activity_version"]),
                    content_version=ver,
                    status="published",
                    locales=locales,
                    timing=deepcopy(dict(raw.get("timing", {}))),
                    assets=deepcopy(assets),
                    has_approved_locales=_has_approved_locales(locales),
                    has_assets=_has_assets(act, assets),
                    ready_to_publish=False,
                    approval_note=(
                        "Built-in approved baseline"
                        if raw.get("review_status") == "approved"
                        else "Built-in provisional baseline pending content review"
                    ),
                )
            )
    return items


@router.post("/admin/content-versions", response_model=ContentVersionOut, status_code=201)
def create_content_draft(
    body: ContentDraftCreateIn,
    principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
) -> ContentVersionOut:
    """Create a new draft content version for an activity (cloning baseline fields when omitted)."""
    lock_admin_accounts(db, principal)
    if body.activity not in CURRENT_CONTENT_VERSIONS:
        raise HTTPException(status_code=422, detail="activity is not playable")
    baseline = MANIFESTS[body.activity, CURRENT_CONTENT_VERSIONS[body.activity]]
    if body.activity_version and body.activity_version != baseline["activity_version"]:
        raise HTTPException(status_code=422, detail="unsupported activity version")
    if body.timing is not None and any(
        type(body.timing.get(k)) is not type(v) or (type(v) is int and body.timing[k] <= 0)
        for k, v in baseline["timing"].items()
    ):
        raise HTTPException(status_code=422, detail="invalid activity timing")
    if body.timing is not None:
        for key in ("trial_count", "grid_size", "lengths", "go_count", "nogo_count"):
            if key in baseline["timing"] and body.timing[key] != baseline["timing"][key]:
                raise HTTPException(status_code=422, detail="timing conflicts with the game format")
    if (body.activity, body.content_version) in MANIFESTS:
        raise HTTPException(
            status_code=409,
            detail="a built-in published version with this content_version already exists",
        )
    existing = db.scalar(
        select(ActivityContentVersion.id).where(
            ActivityContentVersion.activity == body.activity,
            ActivityContentVersion.content_version == body.content_version,
        )
    )
    if existing is not None:
        raise HTTPException(
            status_code=409, detail="this content_version already exists for the activity"
        )

    base = get_manifest(body.activity, db=db)
    activity_version = body.activity_version or (base.activity_version if base else "1.0.0")
    locales = (
        body.locales
        if body.locales is not None
        else (list(base.locales) if base else ["en", "ur", "ur-Latn"])
    )
    timing = body.timing if body.timing is not None else (deepcopy(base.timing) if base else {})
    assets = body.assets if body.assets is not None else (deepcopy(base.assets) if base else {})
    trial_schema = (
        body.trial_schema
        if body.trial_schema is not None
        else (deepcopy(base.trial_schema) if base else {})
    )

    row = ActivityContentVersion(
        activity=body.activity,
        activity_version=activity_version,
        content_version=body.content_version,
        status="draft",
        locales=locales,
        timing=timing,
        assets=assets,
        trial_schema=trial_schema,
        created_by=principal.user_id,
    )
    db.add(row)
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise HTTPException(
            status_code=409, detail="this content_version already exists for the activity"
        ) from exc
    db.refresh(row)
    return _db_row_to_out(row, {})


@router.post("/admin/content-versions/{version_id}/approve", response_model=ContentVersionOut)
def approve_content_version(
    version_id: UUID,
    body: ContentApproveIn,
    principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
) -> ContentVersionOut:
    """Record explicit owner/admin approval on a draft content version."""
    lock_admin_accounts(db, principal)
    row = db.scalar(
        select(ActivityContentVersion)
        .where(ActivityContentVersion.id == version_id)
        .with_for_update()
    )
    if row is None:
        raise HTTPException(status_code=404, detail="content version not found")
    if row.status != "draft":
        raise HTTPException(status_code=409, detail="only drafts can be approved")
    if not _has_approved_locales(row.locales):
        raise HTTPException(
            status_code=422, detail="draft must include approved locales before approval"
        )
    if not _has_assets(row.activity, row.assets):
        raise HTTPException(
            status_code=422, detail="draft must include approved assets before approval"
        )

    row.status = "approved"
    row.approved_by = principal.user_id
    row.approved_at = datetime.now(UTC)
    row.approval_note = body.note
    db.commit()
    db.refresh(row)
    names = _user_names(db, {row.approved_by} if row.approved_by else set())
    return _db_row_to_out(row, names)


@router.post("/admin/content-versions/{version_id}/publish", response_model=ContentVersionOut)
def publish_content_version(
    version_id: UUID,
    principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
) -> ContentVersionOut:
    """Publish an approved content version as immutable live catalog content."""
    lock_admin_accounts(db, principal)
    row = db.scalar(
        select(ActivityContentVersion)
        .where(ActivityContentVersion.id == version_id)
        .with_for_update()
    )
    if row is None:
        raise HTTPException(status_code=404, detail="content version not found")
    if row.status == "published":
        raise HTTPException(status_code=409, detail="content version is already published")
    if row.status != "approved" or row.approved_at is None:
        raise HTTPException(
            status_code=409, detail="content version must be approved before publishing"
        )
    if not _has_approved_locales(row.locales) or not _has_assets(row.activity, row.assets):
        raise HTTPException(
            status_code=422, detail="content version fails locale or asset readiness checks"
        )

    row.status = "published"
    row.published_by = principal.user_id
    row.published_at = datetime.now(UTC)
    db.commit()
    db.refresh(row)
    user_ids = {uid for uid in (row.approved_by, row.published_by) if uid is not None}
    return _db_row_to_out(row, _user_names(db, user_ids))
