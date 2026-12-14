"""Read both B04 ledgers without copying rows or dual-writing new actions."""

from sqlalchemy import case, func, literal, select, union_all

from app.models import AdminAction, StaffAuditEvent

# The lifecycle is one-way. A target has at most one creation and one deactivation.
# Prefer the canonical local record for overlapping imports.
legacy = StaffAuditEvent
action = literal("staff_") + legacy.action
local = select(
    AdminAction.id,
    AdminAction.target_id,
    AdminAction.admin_id,
    AdminAction.action,
    AdminAction.at,
    AdminAction.reason,
    AdminAction.previous_status,
    AdminAction.new_status,
).where(AdminAction.action.in_(("staff_created", "staff_deactivated")))
ranked = (
    select(
        legacy.id,
        legacy.target_user_id,
        legacy.actor_user_id,
        action.label("action"),
        legacy.created_at,
        legacy.reason,
        case((legacy.action == "deactivated", "active")).label("previous_status"),
        case((legacy.action == "deactivated", "deactivated"), else_="active").label("new_status"),
        func.row_number()
        .over(
            partition_by=(legacy.target_user_id, legacy.action),
            order_by=(legacy.created_at.desc(), legacy.id),
        )
        .label("position"),
    )
    .where(
        ~select(AdminAction.id)
        .where(AdminAction.target_id == legacy.target_user_id, AdminAction.action == action)
        .exists()
    )
    .subquery()
)
r = ranked.c
historical = select(
    r.id,
    r.target_user_id,
    r.actor_user_id,
    r.action,
    r.created_at,
    r.reason,
    r.previous_status,
    r.new_status,
).where(r.position == 1)
lifecycle = union_all(local, historical).subquery("lifecycle")
