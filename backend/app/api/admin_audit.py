"""AD01 — Admin-only Access Audit Explorer.

Searches existing audit sources (CareTeamGrant grants/revocations, StaffAuditEvent
lifecycle actions, and per-child AccessLog entries) with strict admin authorization and
data minimization (never returns phones, child names, or raw payloads).
"""

from datetime import UTC, date, datetime, time
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import String, case, cast, func, literal, or_, select, true, union_all
from sqlalchemy.orm import Session, aliased

from app.auth.access import Principal
from app.auth.deps import require_roles
from app.db import get_db
from app.models import AccessLog, CareTeamGrant, User
from app.schemas.admin_audit import AdminAuditEventOut, AdminAuditPageOut, AuditActionType
from app.staff_history import lifecycle

router = APIRouter(tags=["admin-audit"])
admin_only = require_roles("admin")

# Use a single ordered relation for all filters, including offsets beyond 500.
g = CareTeamGrant
a = AccessLog
s = lifecycle.c
events = union_all(
    select(
        (literal("grant:") + cast(g.id, String)).label("id"),
        g.granted_at.label("occurred_at"),
        literal("grant_created").label("action_type"),
        g.granted_by.label("actor_user_id"),
        g.user_id.label("target_user_id"),
        g.child_id,
        literal("granted").label("outcome"),
        g.role.label("detail"),
        literal(None, String).label("actor_role"),
    ),
    select(
        literal("revoke:") + cast(g.id, String),
        g.revoked_at,
        literal("grant_revoked"),
        g.granted_by,
        g.user_id,
        g.child_id,
        literal("recorded"),
        g.role,
        literal(None),
    ).where(g.revoked_at.is_not(None)),
    select(
        literal("staff:") + cast(s.id, String),
        s.at,
        s.action,
        s.admin_id,
        s.target_id,
        literal(None),
        literal("recorded"),
        s.reason,
        literal(None),
    ),
    select(
        literal("access:") + cast(a.id, String),
        a.at,
        literal("child_access"),
        a.user_id,
        literal(None),
        a.child_id,
        case((a.granted, "granted"), else_="denied"),
        a.method + " " + a.access,
        a.role,
    ),
).subquery("events")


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

    e = events.c
    query = select(events)
    if action_type is not None:
        query = query.where(e.action_type == action_type)
    if staff_user_id is not None:
        query = query.where(
            or_(e.actor_user_id == staff_user_id, e.target_user_id == staff_user_id)
        )
    if child_id is not None:
        query = query.where(e.child_id == child_id)
    if start_dt is not None:
        query = query.where(e.occurred_at >= start_dt)
    if end_dt is not None:
        query = query.where(e.occurred_at <= end_dt)

    # Count the full result even on an empty page, in the same database snapshot.
    filtered = query.cte("filtered")
    count = select(func.count().label("total")).select_from(filtered).subquery()
    page = (
        select(filtered)
        .order_by(filtered.c.occurred_at.desc(), filtered.c.id.desc())
        .offset(offset)
        .limit(limit)
        .subquery()
    )

    actor, target = aliased(User), aliased(User)
    rows = (
        db.execute(
            select(
                count.c.total,
                page,
                actor.name.label("actor_name"),
                actor.role.label("current_role"),
                target.name.label("target_name"),
                target.role.label("target_role"),
            )
            .select_from(count)
            .outerjoin(page, true())
            .outerjoin(actor, actor.id == page.c.actor_user_id)
            .outerjoin(target, target.id == page.c.target_user_id)
            .order_by(page.c.occurred_at.desc(), page.c.id.desc())
        )
        .mappings()
        .all()
    )
    total = rows[0]["total"]
    items = [
        AdminAuditEventOut.model_validate(
            {**row, "actor_role": row["actor_role"] or row["current_role"]}
        )
        for row in rows
        if row["id"] is not None
    ]
    return AdminAuditPageOut(
        items=items, total=total, limit=limit, offset=offset, has_more=offset + len(items) < total
    )
