"""Record staff lifecycle and administrative review actions."""

import sqlalchemy as sa

from alembic import op

revision = "b04a71c2e9d6"
down_revision = "8b3c9e1d4a72"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_index("ix_users_role_is_active", "users", ["role", "is_active"])
    op.create_table(
        "admin_actions",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column("admin_id", sa.Uuid(), sa.ForeignKey("users.id"), nullable=False),
        sa.Column("target_id", sa.Uuid(), nullable=False),
        sa.Column("action", sa.String(), nullable=False),
        sa.Column("previous_status", sa.String()),
        sa.Column("new_status", sa.String(), nullable=False),
        sa.Column("reason", sa.String(1000)),
        sa.Column("at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False),
        sa.CheckConstraint(
            "action IN ('staff_created','staff_deactivated','safety_flag_reviewed','support_signal_reviewed')",
            name="ck_admin_actions_action",
        ),
        sa.CheckConstraint(
            "(action = 'staff_deactivated' AND reason IS NOT NULL AND length(trim(reason)) > 0)"
            " OR (action <> 'staff_deactivated' AND reason IS NULL)",
            name="ck_admin_actions_reason",
        ),
    )
    op.create_index("ix_admin_actions_admin_id", "admin_actions", ["admin_id"])
    op.create_index("ix_admin_actions_target", "admin_actions", ["target_id", "at"])
    op.create_index(
        "uq_admin_actions_staff_lifecycle",
        "admin_actions",
        ["target_id", "action"],
        unique=True,
        postgresql_where=sa.text("action IN ('staff_created','staff_deactivated')"),
    )


def downgrade() -> None:
    op.drop_table("admin_actions")
    op.drop_index("ix_users_role_is_active", table_name="users")
