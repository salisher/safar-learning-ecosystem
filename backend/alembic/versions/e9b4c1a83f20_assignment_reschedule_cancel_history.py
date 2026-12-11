"""add practice assignment cancel columns and change history table

Revision ID: e9b4c1a83f20
Revises: d7a9f2e41c6b
Create Date: 2026-12-11 12:05:00.000000+00:00
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "e9b4c1a83f20"
down_revision: str | Sequence[str] | None = "d7a9f2e41c6b"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.add_column(
        "practice_assignments",
        sa.Column("cancelled_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.add_column(
        "practice_assignments",
        sa.Column("cancelled_by", sa.Uuid(), nullable=True),
    )
    op.add_column(
        "practice_assignments",
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=True),
    )
    op.create_foreign_key(
        "fk_practice_assignments_cancelled_by_users",
        "practice_assignments",
        "users",
        ["cancelled_by"],
        ["id"],
        ondelete="SET NULL",
    )

    op.create_table(
        "practice_assignment_events",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("assignment_id", sa.Uuid(), nullable=False),
        sa.Column("actor_user_id", sa.Uuid(), nullable=True),
        sa.Column("action", sa.String(length=24), nullable=False),
        sa.Column("previous_due_date", sa.Date(), nullable=True),
        sa.Column("new_due_date", sa.Date(), nullable=True),
        sa.Column("reason", sa.String(length=500), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "action IN ('rescheduled', 'cancelled')",
            name="ck_practice_assignment_events_action",
        ),
        sa.ForeignKeyConstraint(["actor_user_id"], ["users.id"], ondelete="SET NULL"),
        sa.ForeignKeyConstraint(["assignment_id"], ["practice_assignments.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        op.f("ix_practice_assignment_events_actor_user_id"),
        "practice_assignment_events",
        ["actor_user_id"],
        unique=False,
    )
    op.create_index(
        op.f("ix_practice_assignment_events_assignment_id"),
        "practice_assignment_events",
        ["assignment_id"],
        unique=False,
    )


def downgrade() -> None:
    op.drop_index(
        op.f("ix_practice_assignment_events_assignment_id"),
        table_name="practice_assignment_events",
    )
    op.drop_index(
        op.f("ix_practice_assignment_events_actor_user_id"),
        table_name="practice_assignment_events",
    )
    op.drop_table("practice_assignment_events")
    op.drop_constraint(
        "fk_practice_assignments_cancelled_by_users",
        "practice_assignments",
        type_="foreignkey",
    )
    op.drop_column("practice_assignments", "updated_at")
    op.drop_column("practice_assignments", "cancelled_by")
    op.drop_column("practice_assignments", "cancelled_at")
