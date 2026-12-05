"""widen email_verification_code to hold hashed token

The column stored a 6-digit plaintext code originally, but the app now stores
a SHA-256 hex digest (64 chars) via hash_verification_token(). SQLite ignores
VARCHAR length so this went unnoticed in dev/test, but PostgreSQL enforces it
and rejected registration with "value too long for type character varying(6)".

Revision ID: d7e8f9a0b1c2
Revises: f3a4b5c6d7e8
Create Date: 2026-12-05 11:30:00.000000

"""

from typing import Sequence, Union

from alembic import op
import sqlalchemy as sa


revision: str = "d7e8f9a0b1c2"
down_revision: Union[str, None] = "f3a4b5c6d7e8"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    op.alter_column(
        "users",
        "email_verification_code",
        existing_type=sa.String(length=6),
        type_=sa.String(length=64),
        existing_nullable=True,
    )


def downgrade() -> None:
    op.alter_column(
        "users",
        "email_verification_code",
        existing_type=sa.String(length=64),
        type_=sa.String(length=6),
        existing_nullable=True,
    )
