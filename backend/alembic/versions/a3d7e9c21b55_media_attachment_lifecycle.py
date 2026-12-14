"""add media attachment lifecycle, clip_key idempotency, and metadata columns

Revision ID: a3d7e9c21b55
Revises: f2c8d9e15a44
Create Date: 2026-12-14 12:45:00.000000+00:00
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "a3d7e9c21b55"
down_revision: str | Sequence[str] | None = "f2c8d9e15a44"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.add_column("media_objects", sa.Column("clip_key", sa.String(length=128), nullable=True))
    op.add_column(
        "media_objects",
        sa.Column("status", sa.String(length=16), server_default="pending", nullable=False),
    )
    op.add_column("media_objects", sa.Column("content_type", sa.String(length=64), nullable=True))
    op.add_column("media_objects", sa.Column("byte_size", sa.Integer(), nullable=True))
    op.add_column("media_objects", sa.Column("duration_ms", sa.Integer(), nullable=True))
    op.add_column(
        "media_objects", sa.Column("attached_at", sa.DateTime(timezone=True), nullable=True)
    )
    op.add_column(
        "media_objects", sa.Column("expires_at", sa.DateTime(timezone=True), nullable=True)
    )
    op.create_check_constraint(
        "ck_media_objects_status",
        "media_objects",
        "status IN ('pending', 'attached', 'abandoned')",
    )
    op.create_index(
        "ix_media_objects_run_clip_key",
        "media_objects",
        ["activity_run_id", "clip_key"],
        unique=True,
        postgresql_where=sa.text("clip_key IS NOT NULL"),
    )


def downgrade() -> None:
    op.drop_index(
        "ix_media_objects_run_clip_key",
        table_name="media_objects",
        postgresql_where=sa.text("clip_key IS NOT NULL"),
    )
    op.drop_constraint("ck_media_objects_status", "media_objects", type_="check")
    op.drop_column("media_objects", "expires_at")
    op.drop_column("media_objects", "attached_at")
    op.drop_column("media_objects", "duration_ms")
    op.drop_column("media_objects", "byte_size")
    op.drop_column("media_objects", "content_type")
    op.drop_column("media_objects", "status")
    op.drop_column("media_objects", "clip_key")
