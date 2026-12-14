"""activity content review and versioned publishing

Revision ID: d7a9f2e41c6b
Revises: c4e2a7f91b03
Create Date: 2026-12-11 11:30:00.000000

"""

from collections.abc import Sequence

import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

from alembic import op

# revision identifiers, used by Alembic.
revision: str = "d7a9f2e41c6b"
down_revision: str | Sequence[str] | None = "c4e2a7f91b03"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "activity_content_versions",
        sa.Column("id", sa.UUID(), nullable=False),
        sa.Column("activity", sa.String(length=80), nullable=False),
        sa.Column("activity_version", sa.String(length=32), nullable=False),
        sa.Column("content_version", sa.String(length=32), nullable=False),
        sa.Column("status", sa.String(length=24), nullable=False),
        sa.Column("locales", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("timing", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("assets", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("trial_schema", postgresql.JSONB(astext_type=sa.Text()), nullable=False),
        sa.Column("created_by", sa.UUID(), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column("approved_by", sa.UUID(), nullable=True),
        sa.Column("approved_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("approval_note", sa.String(length=500), nullable=True),
        sa.Column("published_by", sa.UUID(), nullable=True),
        sa.Column("published_at", sa.DateTime(timezone=True), nullable=True),
        sa.CheckConstraint(
            "status IN ('draft', 'approved', 'published')",
            name="ck_activity_content_versions_status",
        ),
        sa.CheckConstraint(
            "status != 'published' OR (approved_at IS NOT NULL AND published_at IS NOT NULL)",
            name="ck_activity_content_versions_published_requires_approval",
        ),
        sa.ForeignKeyConstraint(["approved_by"], ["users.id"], ondelete="SET NULL"),
        sa.ForeignKeyConstraint(["created_by"], ["users.id"], ondelete="SET NULL"),
        sa.ForeignKeyConstraint(["published_by"], ["users.id"], ondelete="SET NULL"),
        sa.PrimaryKeyConstraint("id"),
        sa.UniqueConstraint(
            "activity",
            "content_version",
            name="uq_activity_content_versions_activity_version",
        ),
    )
    op.create_index(
        "ix_activity_content_versions_activity",
        "activity_content_versions",
        ["activity"],
        unique=False,
    )
    op.create_index(
        "ix_activity_content_versions_activity_status_published",
        "activity_content_versions",
        ["activity", "status", "published_at"],
        unique=False,
    )


def downgrade() -> None:
    op.drop_index(
        "ix_activity_content_versions_activity_status_published",
        table_name="activity_content_versions",
    )
    op.drop_index(
        "ix_activity_content_versions_activity",
        table_name="activity_content_versions",
    )
    op.drop_table("activity_content_versions")
