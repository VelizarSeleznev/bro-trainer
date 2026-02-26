"""initial schema

Revision ID: 0001_initial
Revises:
Create Date: 2026-02-25 21:40:00
"""

from alembic import op
import sqlalchemy as sa

# revision identifiers, used by Alembic.
revision = "0001_initial"
down_revision = None
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        "devices",
        sa.Column("id", sa.String(length=128), primary_key=True),
        sa.Column("platform", sa.String(length=32), nullable=False),
        sa.Column("name", sa.String(length=128), nullable=False),
        sa.Column("last_seen_at", sa.DateTime(timezone=True), nullable=True),
    )

    op.create_table(
        "device_configs",
        sa.Column("device_id", sa.String(length=128), primary_key=True),
        sa.Column("threshold_minutes", sa.Integer(), nullable=False),
        sa.Column("cooldown_minutes", sa.Integer(), nullable=False),
        sa.Column("distracting_apps", sa.JSON(), nullable=False),
        sa.Column("enabled", sa.Boolean(), nullable=False),
    )

    op.create_table(
        "activity_chunks",
        sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
        sa.Column("device_id", sa.String(length=128), nullable=False),
        sa.Column("started_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("ended_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("app_id", sa.String(length=256), nullable=False),
        sa.Column("category", sa.String(length=32), nullable=False),
    )

    op.create_table(
        "daily_status",
        sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
        sa.Column("date", sa.Date(), nullable=False),
        sa.Column("workout_done_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("done_source", sa.String(length=32), nullable=True),
        sa.Column("snoozed_until", sa.DateTime(timezone=True), nullable=True),
    )
    op.create_unique_constraint("uq_daily_status_date", "daily_status", ["date"])

    op.create_table(
        "intervention_events",
        sa.Column("id", sa.Integer(), primary_key=True, autoincrement=True),
        sa.Column("device_id", sa.String(length=128), nullable=False),
        sa.Column("triggered_at", sa.DateTime(timezone=True), nullable=False),
        sa.Column("reason", sa.String(length=64), nullable=False),
        sa.Column("action", sa.String(length=64), nullable=False),
    )


def downgrade() -> None:
    op.drop_table("intervention_events")
    op.drop_constraint("uq_daily_status_date", "daily_status", type_="unique")
    op.drop_table("daily_status")
    op.drop_table("activity_chunks")
    op.drop_table("device_configs")
    op.drop_table("devices")
