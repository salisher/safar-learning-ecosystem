import hashlib
import json
from typing import Annotated

from fastapi import Header, HTTPException
from pydantic import BaseModel
from sqlalchemy import select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.orm import Session

from app.auth.access import Principal
from app.models.sessions import IdempotentStart

IdempotencyKey = Annotated[
    str | None,
    Header(alias="Idempotency-Key", min_length=1, max_length=255),
]


def _digest(value: object) -> str:
    canonical = json.dumps(value, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(canonical.encode()).hexdigest()


def create_start[Start: IdempotentStart](
    db: Session,
    model: type[Start],
    payload: BaseModel,
    principal: Principal,
    key: str | None,
    *,
    defaults: dict[str, object] | None = None,
) -> Start:
    """Create a start after the caller's play access has been checked."""
    values = payload.model_dump()
    if defaults:
        for field, default_value in defaults.items():
            if values.get(field) is None:
                values[field] = default_value
    row: Start | None
    if key is None:
        row = model(**values)
        db.add(row)
    else:
        # Each resource table has its own unique index, so endpoints have independent keys.
        caller = "system" if principal.is_system else str(principal.user_id)
        key_hash = _digest([caller, key])
        payload_snapshot = payload.model_dump(mode="json")
        # Retain hashes already persisted by pre-assignment clients.
        if payload_snapshot.get("assignment_id") is None:
            payload_snapshot.pop("assignment_id", None)
        payload_hash = _digest(payload_snapshot)
        row = db.scalar(
            insert(model)
            .values(**values, start_key_hash=key_hash, start_payload_hash=payload_hash)
            .on_conflict_do_nothing(index_elements=[model.start_key_hash])
            .returning(model)
        )
        if row is None:
            # A conflicting insert waits for its winner. A new statement at PostgreSQL's
            # default READ COMMITTED isolation sees that committed row.
            row = db.scalar(select(model).where(model.start_key_hash == key_hash))
            if row is None:
                raise HTTPException(status_code=409, detail="Original start is no longer available")
            if row.start_payload_hash != payload_hash:
                raise HTTPException(
                    status_code=409, detail="Idempotency-Key already used with a different payload"
                )
            return row

    db.commit()
    db.refresh(row)
    return row
