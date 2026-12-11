"""AD01 — Admin-only Access Audit Explorer.

Searches existing audit sources (CareTeamGrant grants/revocations, StaffAuditEvent
lifecycle actions, and per-child AccessLog entries) with strict admin authorization and
data minimization (never returns phones, child names, or raw payloads).
"""

from datetime import UTC, date, datetime, time
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from app.auth.access import Principal
from app.auth.deps import require_roles
from app.db import get_db
from app.models import AccessLog, CareTeamGrant, StaffAuditEvent, User
from app.schemas.admin_audit import AdminAuditEventOut, AdminAuditPageOut, AuditActionType

router = APIRouter(tags=["admin-audit"])
admin_only = require_roles("admin")

# Cap per-source scan size so broad unfiltered searches stay bounded and predictable.
_SOURCE_SCAN_LIMIT = 500


def _user_lookup(db: Session, user_ids: set[UUID]) -> dict[UUID, tuple[str | None, str]]:
    if not user_ids:
        return {}
    rows = db.execute(select(User.id, User.name, User.role).where(User.id.in_(user_ids))).all()
    return {uid: (name, role) for uid, name, role in rows}


@router.get("/admin/audit-events", response_model=AdminAuditPageOut)
def search_audit_events(
    action_type: AuditActionType | None = None,
    staff_user_id: UUID | None = None,
    child_id: UUID | None = None,
    date_from: date | None = None,
    date_to: date | None = None,
    limit: int = Query(default=25, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    _principal: Principal = Depends(admin_only),
    db: Session = Depends(get_db),
) -> AdminAuditPageOut:
    """Admin-only paginated search over access grants, revocations, staff lifecycle
    actions, and child access attempts."""
    if date_from is not None and date_to is not None and date_from > date_to:
        raise HTTPException(status_code=422, detail="date_from must be on or before date_to")

    start_dt = datetime.combine(date_from, time.min, tzinfo=UTC) if date_from is not None else None
    end_dt = datetime.combine(date_to, time.max, tzinfo=UTC) if date_to is not None else None

    raw_events: list[AdminAuditEventOut] = []
    referenced_users: set[UUID] = set()

    # 1. Care-team access grants & revocations
    if action_type in (None, "grant_created", "grant_revoked"):
        grant_query = select(CareTeamGrant)
        if staff_user_id is not None:
            grant_query = grant_query.where(
                or_(
                    CareTeamGrant.user_id == staff_user_id,
                    CareTeamGrant.granted_by == staff_user_id,
                )
            )
        if child_id is not None:
            grant_query = grant_query.where(CareTeamGrant.child_id == child_id)
        grants = list(
            db.scalars(
                grant_query.order_by(CareTeamGrant.granted_at.desc()).limit(_SOURCE_SCAN_LIMIT)
            ).all()
        )
        for grant in grants:
            if (
                action_type in (None, "grant_created")
                and (start_dt is None or grant.granted_at >= start_dt)
                and (end_dt is None or grant.granted_at <= end_dt)
            ):
                referenced_users.update({grant.granted_by, grant.user_id})
                raw_events.append(
                    AdminAuditEventOut(
                        id=f"grant:{grant.id}",
                        occurred_at=grant.granted_at,
                        action_type="grant_created",
                        actor_user_id=grant.granted_by,
                        target_user_id=grant.user_id,
                        target_role=grant.role,
                        child_id=grant.child_id,
                        outcome="granted",
                        detail=f"{grant.role} access granted",
                    )
                )
            if (
                grant.revoked_at is not None
                and action_type in (None, "grant_revoked")
                and (start_dt is None or grant.revoked_at >= start_dt)
                and (end_dt is None or grant.revoked_at <= end_dt)
            ):
                referenced_users.update({grant.granted_by, grant.user_id})
                raw_events.append(
                    AdminAuditEventOut(
                        id=f"revoke:{grant.id}",
                        occurred_at=grant.revoked_at,
                        action_type="grant_revoked",
                        actor_user_id=grant.granted_by,
                        target_user_id=grant.user_id,
                        target_role=grant.role,
                        child_id=grant.child_id,
                        outcome="recorded",
                        detail=f"{grant.role} access revoked",
                    )
                )

    # 2. Staff lifecycle events (created / deactivated) — excluded when filtering by child_id
    if child_id is None and action_type in (None, "staff_created", "staff_deactivated"):
        staff_query = select(StaffAuditEvent)
        if action_type == "staff_created":
            staff_query = staff_query.where(StaffAuditEvent.action == "created")
        elif action_type == "staff_deactivated":
            staff_query = staff_query.where(StaffAuditEvent.action == "deactivated")
        if staff_user_id is not None:
            staff_query = staff_query.where(
                or_(
                    StaffAuditEvent.target_user_id == staff_user_id,
                    StaffAuditEvent.actor_user_id == staff_user_id,
                )
            )
        if start_dt is not None:
            staff_query = staff_query.where(StaffAuditEvent.created_at >= start_dt)
        if end_dt is not None:
            staff_query = staff_query.where(StaffAuditEvent.created_at <= end_dt)
        staff_events = list(
            db.scalars(
                staff_query.order_by(StaffAuditEvent.created_at.desc()).limit(_SOURCE_SCAN_LIMIT)
            ).all()
        )
        for ev in staff_events:
            referenced_users.add(ev.target_user_id)
            if ev.actor_user_id is not None:
                referenced_users.add(ev.actor_user_id)
            mapped_type: AuditActionType = (
                "staff_deactivated" if ev.action == "deactivated" else "staff_created"
            )
            raw_events.append(
                AdminAuditEventOut(
                    id=f"staff:{ev.id}",
                    occurred_at=ev.created_at,
                    action_type=mapped_type,
                    actor_user_id=ev.actor_user_id,
                    target_user_id=ev.target_user_id,
                    child_id=None,
                    outcome="recorded",
                    detail=ev.reason
                    or ("Account deactivated" if ev.action == "deactivated" else "Account created"),
                )
            )

    # 3. Per-child access log entries
    if action_type in (None, "child_access"):
        log_query = select(AccessLog)
        if staff_user_id is not None:
            log_query = log_query.where(AccessLog.user_id == staff_user_id)
        if child_id is not None:
            log_query = log_query.where(AccessLog.child_id == child_id)
        if start_dt is not None:
            log_query = log_query.where(AccessLog.at >= start_dt)
        if end_dt is not None:
            log_query = log_query.where(AccessLog.at <= end_dt)
        logs = list(
            db.scalars(log_query.order_by(AccessLog.at.desc()).limit(_SOURCE_SCAN_LIMIT)).all()
        )
        for log in logs:
            if log.user_id is not None:
                referenced_users.add(log.user_id)
            raw_events.append(
                AdminAuditEventOut(
                    id=f"access:{log.id}",
                    occurred_at=log.at,
                    action_type="child_access",
                    actor_user_id=log.user_id,
                    actor_role=log.role,
                    child_id=log.child_id,
                    outcome="granted" if log.granted else "denied",
                    detail=f"{log.method} {log.path} ({log.access})",
                )
            )

    user_meta = _user_lookup(db, referenced_users)
    enriched: list[AdminAuditEventOut] = []
    for item in raw_events:
        actor_info = user_meta.get(item.actor_user_id) if item.actor_user_id else None
        target_info = user_meta.get(item.target_user_id) if item.target_user_id else None
        enriched.append(
            item.model_copy(
                update={
                    "actor_name": actor_info[0] if actor_info else item.actor_name,
                    "actor_role": item.actor_role or (actor_info[1] if actor_info else None),
                    "target_name": target_info[0] if target_info else item.target_name,
                    "target_role": item.target_role or (target_info[1] if target_info else None),
                }
            )
        )

    enriched.sort(key=lambda row: (row.occurred_at, row.id), reverse=True)
    total = len(enriched)
    page_items = enriched[offset : offset + limit]
    return AdminAuditPageOut(
        items=page_items,
        total=total,
        limit=limit,
        offset=offset,
        has_more=offset + len(page_items) < total,
    )
