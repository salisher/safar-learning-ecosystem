"""Bind activity runs to their starting catalog content_version (B2).

Revision ID: d4f92a8c1b6e
Revises: aa91d04c38e2
"""

import sqlalchemy as sa

from alembic import op

revision = "d4f92a8c1b6e"
down_revision = "aa91d04c38e2"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column("activity_runs", sa.Column("content_version", sa.String(32), nullable=True))


def downgrade() -> None:
    op.drop_column("activity_runs", "content_version")
