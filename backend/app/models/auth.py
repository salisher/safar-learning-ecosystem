import uuid
from datetime import datetime

from sqlalchemy import (
    Boolean,
    CheckConstraint,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    String,
    func,
    text,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import Mapped, mapped_column

from app.models.base import Base

# PROJECT.md §6 roles. Guardians sign themselves up with a phone OTP; teacher, therapist
# and admin accounts are created by an admin (POST /users). "admin" is the owner's team:
# it reviews safety flags and support signals (rule #8) but never edits a child's
# onboarding answers or consent, which belong to the guardian.
USER_ROLES = ("guardian", "teacher", "therapist", "admin")
CARE_TEAM_ROLES = ("teacher", "therapist")
STAFF_ROLES = (*CARE_TEAM_ROLES, "admin")
STAFF_AUDIT_ACTIONS = ("created", "deactivated")


def _in(column: str, values: tuple[str, ...]) -> str:
    return f"{column} IN (" + ", ".join(f"'{v}'" for v in values) + ")"


class User(Base):
    __tablename__ = "users"
    __table_args__ = (
        Index("ix_users_role_is_active", "role", "is_active"),
        CheckConstraint(_in("role", USER_ROLES), name="ck_users_role"),
        CheckConstraint(
            "role = 'guardian' OR guardian_id IS NULL", name="ck_users_guardian_link_role"
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    role: Mapped[str] = mapped_column(String)
    phone: Mapped[str] = mapped_column(String, unique=True, index=True)
    name: Mapped[str | None] = mapped_column(String, nullable=True)
    # Set for a guardian once onboarding has created their guardians row.
    guardian_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("guardians.id"), unique=True, nullable=True
    )
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, server_default="true")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class OtpCode(Base):
    """One-time login codes. Only an HMAC of the code is stored."""

    __tablename__ = "otp_codes"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    phone: Mapped[str] = mapped_column(String, index=True)
    code_hash: Mapped[str] = mapped_column(String)
    attempts: Mapped[int] = mapped_column(Integer, default=0, server_default="0")
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    used_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class CareTeamGrant(Base):
    """A guardian (or admin) gives a teacher or therapist access to one child. Revoking
    keeps the row (revoked_at), so the history of who had access stays readable."""

    __tablename__ = "care_team_grants"
    __table_args__ = (CheckConstraint(_in("role", CARE_TEAM_ROLES), name="ck_care_team_role"),)

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    child_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("children.id", ondelete="CASCADE"), index=True
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id"), index=True
    )
    role: Mapped[str] = mapped_column(String)
    granted_by: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), ForeignKey("users.id"))
    granted_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)


class AccessLog(Base):
    """D6 (2026-10-05): an audit log of every human access to a child's data, including
    refused attempts. Append-only by convention; nothing in the API updates or deletes it.
    child_id has no FK so the record outlives a deleted child."""

    __tablename__ = "access_log"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    # NULL only for the internal "system" principal (scheduler, tutor service).
    user_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id"), nullable=True, index=True
    )
    role: Mapped[str] = mapped_column(String)
    child_id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), index=True)
    access: Mapped[str] = mapped_column(String)
    method: Mapped[str] = mapped_column(String)
    path: Mapped[str] = mapped_column(String)
    granted: Mapped[bool] = mapped_column(Boolean)
    at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class RefreshToken(Base):
    """A long-lived sign-in for one device, so a tablet isn't signed out every week.
    Only a hash is stored. Each use rotates it: the old one is revoked and a new one
    issued. Presenting an already-rotated token means it was copied, so every token for
    that user is revoked and the device must sign in with a code again."""

    __tablename__ = "refresh_tokens"

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), index=True
    )
    token_hash: Mapped[str] = mapped_column(String, unique=True)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class AdminAction(Base):
    """Append-only history. Action identifies the target table; review records contain
    only resource IDs and statuses so child records can follow their own retention policy."""

    __tablename__ = "admin_actions"
    __table_args__ = (
        CheckConstraint(
            "action IN ('staff_created','staff_deactivated','safety_flag_reviewed','support_signal_reviewed')",
            name="ck_admin_actions_action",
        ),
        CheckConstraint(
            "(action = 'staff_deactivated' AND reason IS NOT NULL AND length(trim(reason)) > 0)"
            " OR (action <> 'staff_deactivated' AND reason IS NULL)",
            name="ck_admin_actions_reason",
        ),
        Index("ix_admin_actions_target", "target_id", "at"),
        Index(
            "uq_admin_actions_staff_lifecycle",
            "target_id",
            "action",
            unique=True,
            postgresql_where=text("action IN ('staff_created','staff_deactivated')"),
        ),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    admin_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id"), index=True)
    target_id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True))
    action: Mapped[str] = mapped_column(String)
    previous_status: Mapped[str | None] = mapped_column(String)
    new_status: Mapped[str] = mapped_column(String)
    reason: Mapped[str | None] = mapped_column(String(1000))
    at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class StaffAuditEvent(Base):
    """Append-only audit trail for admin staff lifecycle actions (B04): account creation
    and deactivation, recording the acting admin and written reason."""

    __tablename__ = "staff_audit_events"
    __table_args__ = (
        CheckConstraint(_in("action", STAFF_AUDIT_ACTIONS), name="ck_staff_audit_events_action"),
        Index("ix_staff_audit_events_target_created", "target_user_id", "created_at"),
    )

    id: Mapped[uuid.UUID] = mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    target_user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), index=True
    )
    actor_user_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="SET NULL"), nullable=True, index=True
    )
    action: Mapped[str] = mapped_column(String(32))
    reason: Mapped[str | None] = mapped_column(String(500), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
