from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel

AuditActionType = Literal[
    "grant_created",
    "grant_revoked",
    "staff_created",
    "staff_deactivated",
    "child_access",
]

AuditOutcome = Literal["granted", "denied", "recorded"]


class AdminAuditEventOut(BaseModel):
    id: str
    occurred_at: datetime
    action_type: AuditActionType
    actor_user_id: UUID | None = None
    actor_name: str | None = None
    actor_role: str | None = None
    target_user_id: UUID | None = None
    target_name: str | None = None
    target_role: str | None = None
    child_id: UUID | None = None
    outcome: AuditOutcome
    detail: str | None = None


class AdminAuditPageOut(BaseModel):
    items: list[AdminAuditEventOut]
    total: int
    limit: int
    offset: int
    has_more: bool
