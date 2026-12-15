"""Add teacher classes, rosters, and idempotent batch assignment keys (B02)."""

import sqlalchemy as sa

from alembic import op

revision = "8b3c9e1d4a72"
down_revision = "51ebd7aa621c"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "teacher_classes",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column(
            "teacher_id",
            sa.Uuid(),
            sa.ForeignKey("users.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column("name", sa.String(120), nullable=False),
        sa.Column(
            "created_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False
        ),
    )
    op.create_index("ix_teacher_classes_teacher_id", "teacher_classes", ["teacher_id"])

    op.create_table(
        "teacher_class_members",
        sa.Column("id", sa.Uuid(), primary_key=True),
        sa.Column(
            "class_id",
            sa.Uuid(),
            sa.ForeignKey("teacher_classes.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "child_id",
            sa.Uuid(),
            sa.ForeignKey("children.id", ondelete="CASCADE"),
            nullable=False,
        ),
        sa.Column(
            "added_at", sa.DateTime(timezone=True), server_default=sa.func.now(), nullable=False
        ),
        sa.UniqueConstraint("class_id", "child_id", name="uq_teacher_class_members_class_child"),
    )
    op.create_index("ix_teacher_class_members_class_id", "teacher_class_members", ["class_id"])
    op.create_index("ix_teacher_class_members_child_id", "teacher_class_members", ["child_id"])

    op.add_column("practice_assignments", sa.Column("class_id", sa.Uuid()))
    op.add_column("practice_assignments", sa.Column("batch_key", sa.String(255)))
    op.create_foreign_key(
        "fk_practice_assignments_class_id",
        "practice_assignments",
        "teacher_classes",
        ["class_id"],
        ["id"],
        ondelete="SET NULL",
    )
    op.create_index("ix_practice_assignments_class_id", "practice_assignments", ["class_id"])
    op.create_index(
        "ix_practice_assignments_grant_batch_key",
        "practice_assignments",
        ["grant_id", "batch_key"],
        unique=True,
        postgresql_where=sa.text("batch_key IS NOT NULL"),
    )


def downgrade() -> None:
    op.drop_index("ix_practice_assignments_grant_batch_key", table_name="practice_assignments")
    op.drop_index("ix_practice_assignments_class_id", table_name="practice_assignments")
    op.drop_constraint(
        "fk_practice_assignments_class_id", "practice_assignments", type_="foreignkey"
    )
    op.drop_column("practice_assignments", "batch_key")
    op.drop_column("practice_assignments", "class_id")
    op.drop_index("ix_teacher_class_members_child_id", table_name="teacher_class_members")
    op.drop_index("ix_teacher_class_members_class_id", table_name="teacher_class_members")
    op.drop_table("teacher_class_members")
    op.drop_index("ix_teacher_classes_teacher_id", table_name="teacher_classes")
    op.drop_table("teacher_classes")
