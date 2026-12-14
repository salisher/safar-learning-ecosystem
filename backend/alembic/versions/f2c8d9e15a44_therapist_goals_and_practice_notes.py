"""add therapist practice goals and guardian practice notes tables

Revision ID: f2c8d9e15a44
Revises: e9b4c1a83f20
Create Date: 2026-12-14 11:10:00.000000+00:00
"""

from collections.abc import Sequence

import sqlalchemy as sa

from alembic import op

revision: str = "f2c8d9e15a44"
down_revision: str | Sequence[str] | None = "e9b4c1a83f20"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.create_table(
        "practice_goals",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("child_id", sa.Uuid(), nullable=False),
        sa.Column("title", sa.String(length=200), nullable=False),
        sa.Column("suggested_activity", sa.String(length=64), nullable=True),
        sa.Column("follow_up_date", sa.Date(), nullable=True),
        sa.Column("status", sa.String(length=16), nullable=False),
        sa.Column("created_by", sa.Uuid(), nullable=True),
        sa.Column("updated_by", sa.Uuid(), nullable=True),
        sa.Column("reviewed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint("status IN ('open', 'reviewed')", name="ck_practice_goals_status"),
        sa.ForeignKeyConstraint(["child_id"], ["children.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["created_by"], ["users.id"], ondelete="SET NULL"),
        sa.ForeignKeyConstraint(["updated_by"], ["users.id"], ondelete="SET NULL"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        op.f("ix_practice_goals_child_id"), "practice_goals", ["child_id"], unique=False
    )
    op.create_index(
        op.f("ix_practice_goals_created_by"), "practice_goals", ["created_by"], unique=False
    )
    op.create_index(
        op.f("ix_practice_goals_updated_by"), "practice_goals", ["updated_by"], unique=False
    )

    op.create_table(
        "practice_goal_events",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("goal_id", sa.Uuid(), nullable=False),
        sa.Column("actor_user_id", sa.Uuid(), nullable=True),
        sa.Column("action", sa.String(length=16), nullable=False),
        sa.Column("note", sa.String(length=500), nullable=True),
        sa.Column("follow_up_date", sa.Date(), nullable=True),
        sa.Column("suggested_activity", sa.String(length=64), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "action IN ('created', 'updated', 'reviewed', 'reopened')",
            name="ck_practice_goal_events_action",
        ),
        sa.ForeignKeyConstraint(["actor_user_id"], ["users.id"], ondelete="SET NULL"),
        sa.ForeignKeyConstraint(["goal_id"], ["practice_goals.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        op.f("ix_practice_goal_events_actor_user_id"),
        "practice_goal_events",
        ["actor_user_id"],
        unique=False,
    )
    op.create_index(
        op.f("ix_practice_goal_events_goal_id"),
        "practice_goal_events",
        ["goal_id"],
        unique=False,
    )

    op.create_table(
        "practice_notes",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("child_id", sa.Uuid(), nullable=False),
        sa.Column("activity", sa.String(length=64), nullable=True),
        sa.Column("what_helped", sa.String(length=1000), nullable=False),
        sa.Column("try_next", sa.String(length=1000), nullable=False),
        sa.Column("status", sa.String(length=16), nullable=False),
        sa.Column("author_user_id", sa.Uuid(), nullable=True),
        sa.Column("shared_by", sa.Uuid(), nullable=True),
        sa.Column("shared_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.Column(
            "updated_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint("status IN ('draft', 'shared')", name="ck_practice_notes_status"),
        sa.CheckConstraint(
            "status != 'shared' OR shared_at IS NOT NULL",
            name="ck_practice_notes_shared_has_timestamp",
        ),
        sa.ForeignKeyConstraint(["author_user_id"], ["users.id"], ondelete="SET NULL"),
        sa.ForeignKeyConstraint(["child_id"], ["children.id"], ondelete="CASCADE"),
        sa.ForeignKeyConstraint(["shared_by"], ["users.id"], ondelete="SET NULL"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        op.f("ix_practice_notes_author_user_id"),
        "practice_notes",
        ["author_user_id"],
        unique=False,
    )
    op.create_index(
        op.f("ix_practice_notes_child_id"), "practice_notes", ["child_id"], unique=False
    )
    op.create_index(
        op.f("ix_practice_notes_shared_by"), "practice_notes", ["shared_by"], unique=False
    )

    op.create_table(
        "practice_note_events",
        sa.Column("id", sa.Uuid(), nullable=False),
        sa.Column("note_id", sa.Uuid(), nullable=False),
        sa.Column("actor_user_id", sa.Uuid(), nullable=True),
        sa.Column("action", sa.String(length=16), nullable=False),
        sa.Column(
            "created_at",
            sa.DateTime(timezone=True),
            server_default=sa.text("now()"),
            nullable=False,
        ),
        sa.CheckConstraint(
            "action IN ('created', 'updated', 'shared')",
            name="ck_practice_note_events_action",
        ),
        sa.ForeignKeyConstraint(["actor_user_id"], ["users.id"], ondelete="SET NULL"),
        sa.ForeignKeyConstraint(["note_id"], ["practice_notes.id"], ondelete="CASCADE"),
        sa.PrimaryKeyConstraint("id"),
    )
    op.create_index(
        op.f("ix_practice_note_events_actor_user_id"),
        "practice_note_events",
        ["actor_user_id"],
        unique=False,
    )
    op.create_index(
        op.f("ix_practice_note_events_note_id"),
        "practice_note_events",
        ["note_id"],
        unique=False,
    )


def downgrade() -> None:
    op.drop_index(op.f("ix_practice_note_events_note_id"), table_name="practice_note_events")
    op.drop_index(op.f("ix_practice_note_events_actor_user_id"), table_name="practice_note_events")
    op.drop_table("practice_note_events")

    op.drop_index(op.f("ix_practice_notes_shared_by"), table_name="practice_notes")
    op.drop_index(op.f("ix_practice_notes_child_id"), table_name="practice_notes")
    op.drop_index(op.f("ix_practice_notes_author_user_id"), table_name="practice_notes")
    op.drop_table("practice_notes")

    op.drop_index(op.f("ix_practice_goal_events_goal_id"), table_name="practice_goal_events")
    op.drop_index(op.f("ix_practice_goal_events_actor_user_id"), table_name="practice_goal_events")
    op.drop_table("practice_goal_events")

    op.drop_index(op.f("ix_practice_goals_updated_by"), table_name="practice_goals")
    op.drop_index(op.f("ix_practice_goals_created_by"), table_name="practice_goals")
    op.drop_index(op.f("ix_practice_goals_child_id"), table_name="practice_goals")
    op.drop_table("practice_goals")
