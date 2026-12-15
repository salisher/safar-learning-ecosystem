"""Track Speak This Line transcription and manual ratings."""

import sqlalchemy as sa

from alembic import op

revision = "c81f42d039a6"
down_revision = "b6e4c0fa2d19"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "speech_attempts",
        sa.Column(
            "media_id",
            sa.Uuid(),
            sa.ForeignKey("media_objects.id", ondelete="CASCADE"),
            primary_key=True,
        ),
        sa.Column("prompt_locale", sa.String(8), nullable=False),
        sa.Column("status", sa.String(16), nullable=False),
        sa.Column("attempts", sa.Integer(), nullable=False),
        sa.Column("available_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("transcript", sa.Text()),
        sa.Column("model", sa.String(100)),
        sa.Column("rating", sa.String(16)),
        sa.Column("reviewer_id", sa.Uuid(), sa.ForeignKey("users.id")),
        sa.Column("reviewed_at", sa.DateTime(timezone=True)),
        sa.CheckConstraint(
            "status IN ('pending', 'ready', 'unavailable', 'cancelled')",
            name="ck_speech_attempts_status",
        ),
        sa.CheckConstraint(
            "rating IN ('whole_line', 'part_of_line', 'unable_to_rate')",
            name="ck_speech_attempts_rating",
        ),
    )
    op.create_index("ix_speech_attempts_status", "speech_attempts", ["status"])


def downgrade() -> None:
    op.drop_table("speech_attempts")
