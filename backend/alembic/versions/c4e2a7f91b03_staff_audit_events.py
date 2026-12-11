"""staff audit events for admin staff lifecycle

Revision ID: c4e2a7f91b03
Revises: 8b3c9e1d4a72
Create Date: 2026-12-11 10:25:00.000000

"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

# revision identifiers, used by Alembic.
revision: str = "c4e2a7f91b03"
down_revision: str | Sequence[str] | None = "8b3c9e1d4a72"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "staff_audit_events",
        sa.Column("id", sa.UUID(), nullable=False),
        sa.Column("target_user_id", sa.UUID(), nullable=False),
        sa.Column("actor_user_id", sa.UUID(), nullable=True),
        sa.Column("action", sa.String(length=32), nullable=False),
        sa.Column("reason", sa.String(length=500), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "action IN ('created', 'deactivated')",
            name="ck_staff_audit_events_action",
        ),
        sa.ForeignKeyConstraint(["actor_user_id"], ["users.id"], ondelete="SET NULL"),
        sa.ForeignKeyConstraint(["target_user_id"], ["users.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        "ix_staff_audit_events_actor_user_id",
        "staff_audit_events",
        ["actor_user_id"],
        unique=False,
    )
    op.create_index(
        "ix_staff_audit_events_target_created",
        "staff_audit_events",
        ["target_user_id", "created_at"],
        unique=False,
    )
    op.create_index(
        "ix_staff_audit_events_target_user_id",
        "staff_audit_events",
        ["target_user_id"],
        unique=False,
    )


def downgrade() -> None:
    op.drop_index("ix_staff_audit_events_target_user_id", table_name="staff_audit_events")
    op.drop_index("ix_staff_audit_events_target_created", table_name="staff_audit_events")
    op.drop_index("ix_staff_audit_events_actor_user_id", table_name="staff_audit_events")
    op.drop_table("staff_audit_events")
