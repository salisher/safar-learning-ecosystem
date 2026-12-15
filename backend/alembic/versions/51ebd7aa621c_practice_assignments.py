"""Add teacher practice assignments and explicit recheck score provenance."""

import sqlalchemy as sa

from alembic import op

revision = "51ebd7aa621c"
down_revision = "d4f92a8c1b6e"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "practice_assignments",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column(
            "grant_id",
            sa.Uuid(),
            sa.ForeignKey("care_team_grants.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("activity", sa.String(), nullable=False),
        sa.Column("activity_version", sa.String(), nullable=False),
        sa.Column("content_version", sa.String(32), nullable=False),
        sa.Column("due_date", sa.Date()),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False
        ),
    )
    op.create_index("ix_practice_assignments_grant_id", "practice_assignments", ["grant_id"])
    op.add_column("activity_runs", sa.Column("assignment_id", sa.Uuid()))
    op.create_foreign_key(
        "fk_activity_runs_assignment_id",
        "activity_runs",
        "practice_assignments",
        ["assignment_id"],
        ["id"],
        ondelete="CASCADE",
    )
    op.create_check_constraint(
        "ck_activity_runs_assignment_day",
        "activity_runs",
        "assignment_id IS NULL OR day_index IS NULL",
    )
    op.create_index("ix_activity_runs_assignment_id", "activity_runs", ["assignment_id"])
    op.create_index(
        "ix_activity_runs_completed_assignment",
        "activity_runs",
        ["assignment_id"],
        unique=True,
        postgresql_where=sa.text("assignment_id IS NOT NULL AND status = 'completed'"),
    )
    op.add_column("skill_scores", sa.Column("recheck_id", sa.Uuid()))
    op.create_foreign_key(
        "fk_skill_scores_recheck_id",
        "skill_scores",
        "rechecks",
        ["recheck_id"],
        ["id"],
        ondelete="SET NULL",
    )
    op.create_index("ix_skill_scores_recheck_id", "skill_scores", ["recheck_id"])


def downgrade() -> None:
    op.drop_index("ix_skill_scores_recheck_id", table_name="skill_scores")
    op.drop_column("skill_scores", "recheck_id")
    op.drop_index("ix_activity_runs_completed_assignment", table_name="activity_runs")
    op.drop_index("ix_activity_runs_assignment_id", table_name="activity_runs")
    op.drop_constraint("ck_activity_runs_assignment_day", "activity_runs", type_="check")
    op.drop_column("activity_runs", "assignment_id")
    op.drop_table("practice_assignments")
