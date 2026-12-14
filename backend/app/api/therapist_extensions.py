from collections import defaultdict
from datetime import UTC, date, datetime
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, Request
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth.access import Access, Principal, authorize_child
from app.auth.deps import current_principal
from app.catalog import get_manifest
from app.db import get_db
from app.models import (
    PracticeGoal,
    PracticeGoalEvent,
    PracticeNote,
    PracticeNoteEvent,
    User,
)
from app.schemas.therapist_extensions import (
    GoalEventAction,
    GoalStatus,
    NoteEventAction,
    NoteStatus,
    PracticeGoalCreateIn,
    PracticeGoalEventOut,
    PracticeGoalOut,
    PracticeGoalUpdateIn,
    PracticeNoteCreateIn,
    PracticeNoteEventOut,
    PracticeNoteOut,
    PracticeNoteUpdateIn,
    SharedPracticeNoteOut,
)
from app.week1.recovery import RESUMABLE_VERSIONS

router = APIRouter(tags=["therapist extensions"])


def _validate_published_activity(db: Session, activity: str | None) -> str | None:
    if activity is None:
        return None
    manifest = get_manifest(activity, db=db)
    if manifest is None or RESUMABLE_VERSIONS.get(activity) != manifest.activity_version:
        raise HTTPException(
            status_code=422, detail="suggested activity is not a published playable game"
        )
    return manifest.activity


def _user_names(db: Session, user_ids: set[UUID]) -> dict[UUID, str]:
    if not user_ids:
        return {}
    rows = db.execute(select(User.id, User.name).where(User.id.in_(user_ids))).all()
    return {uid: name for uid, name in rows if name is not None}


def _goal_out(
    goal: PracticeGoal,
    events: list[PracticeGoalEvent],
    names: dict[UUID, str],
    today: date,
) -> PracticeGoalOut:
    status: GoalStatus = "reviewed" if goal.status == "reviewed" else "open"
    is_due = status == "open" and goal.follow_up_date is not None and goal.follow_up_date <= today
    history: list[PracticeGoalEventOut] = []
    for ev in events:
        action: GoalEventAction = (
            ev.action  # type: ignore[assignment]
            if ev.action in ("created", "updated", "reviewed", "reopened")
            else "updated"
        )
        history.append(
            PracticeGoalEventOut(
                id=ev.id,
                action=action,
                actor_user_id=ev.actor_user_id,
                actor_name=names.get(ev.actor_user_id) if ev.actor_user_id is not None else None,
                note=ev.note,
                follow_up_date=ev.follow_up_date,
                suggested_activity=ev.suggested_activity,
                created_at=ev.created_at,
            )
        )
    return PracticeGoalOut(
        id=goal.id,
        child_id=goal.child_id,
        title=goal.title,
        suggested_activity=goal.suggested_activity,
        follow_up_date=goal.follow_up_date,
        status=status,
        is_follow_up_due=is_due,
        created_by=goal.created_by,
        created_by_name=names.get(goal.created_by) if goal.created_by is not None else None,
        updated_by=goal.updated_by,
        updated_by_name=names.get(goal.updated_by) if goal.updated_by is not None else None,
        reviewed_at=goal.reviewed_at,
        created_at=goal.created_at,
        updated_at=goal.updated_at,
        history=history,
    )


def _note_out(
    note: PracticeNote,
    events: list[PracticeNoteEvent],
    names: dict[UUID, str],
) -> PracticeNoteOut:
    status: NoteStatus = "shared" if note.status == "shared" else "draft"
    history: list[PracticeNoteEventOut] = []
    for ev in events:
        action: NoteEventAction = (
            ev.action  # type: ignore[assignment]
            if ev.action in ("created", "updated", "shared")
            else "updated"
        )
        history.append(
            PracticeNoteEventOut(
                id=ev.id,
                action=action,
                actor_user_id=ev.actor_user_id,
                actor_name=names.get(ev.actor_user_id) if ev.actor_user_id is not None else None,
                created_at=ev.created_at,
            )
        )
    return PracticeNoteOut(
        id=note.id,
        child_id=note.child_id,
        activity=note.activity,
        what_helped=note.what_helped,
        try_next=note.try_next,
        status=status,
        author_user_id=note.author_user_id,
        author_name=names.get(note.author_user_id) if note.author_user_id is not None else None,
        shared_by=note.shared_by,
        shared_by_name=names.get(note.shared_by) if note.shared_by is not None else None,
        shared_at=note.shared_at,
        created_at=note.created_at,
        updated_at=note.updated_at,
        history=history,
    )


def shared_notes_for_child(
    db: Session,
    child_id: UUID,
    *,
    cutoff: datetime | None = None,
) -> list[SharedPracticeNoteOut]:
    stmt = (
        select(PracticeNote)
        .where(
            PracticeNote.child_id == child_id,
            PracticeNote.status == "shared",
            PracticeNote.shared_at.is_not(None),
        )
        .order_by(PracticeNote.shared_at.desc(), PracticeNote.id.desc())
    )
    if cutoff is not None:
        stmt = stmt.where(PracticeNote.shared_at >= cutoff)
    rows = list(db.scalars(stmt).all())
    if not rows:
        return []
    author_ids = {row.author_user_id for row in rows if row.author_user_id is not None}
    names = _user_names(db, author_ids)
    return [
        SharedPracticeNoteOut(
            id=row.id,
            child_id=row.child_id,
            activity=row.activity,
            what_helped=row.what_helped,
            try_next=row.try_next,
            author_name=names.get(row.author_user_id) if row.author_user_id is not None else None,
            shared_at=row.shared_at,
        )
        for row in rows
        if row.shared_at is not None
    ]


@router.get("/children/{child_id}/practice-goals", response_model=list[PracticeGoalOut])
def list_practice_goals(
    child_id: UUID,
    request: Request,
    status: GoalStatus | None = Query(default=None),
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> list[PracticeGoalOut]:
    """TH01: List therapist practice goals & follow-up dates for an authorized child."""
    authorize_child(db, principal, child_id, Access.CLINICAL, request, roles=("therapist",))

    stmt = (
        select(PracticeGoal)
        .where(PracticeGoal.child_id == child_id)
        .order_by(PracticeGoal.updated_at.desc(), PracticeGoal.id.desc())
    )
    if status is not None:
        stmt = stmt.where(PracticeGoal.status == status)
    goals = list(db.scalars(stmt).all())
    if not goals:
        return []

    goal_ids = [g.id for g in goals]
    event_rows = list(
        db.scalars(
            select(PracticeGoalEvent)
            .where(PracticeGoalEvent.goal_id.in_(goal_ids))
            .order_by(PracticeGoalEvent.created_at.desc(), PracticeGoalEvent.id.desc())
        ).all()
    )
    events_by_goal: dict[UUID, list[PracticeGoalEvent]] = defaultdict(list)
    user_ids: set[UUID] = set()
    for g in goals:
        if g.created_by is not None:
            user_ids.add(g.created_by)
        if g.updated_by is not None:
            user_ids.add(g.updated_by)
    for ev in event_rows:
        events_by_goal[ev.goal_id].append(ev)
        if ev.actor_user_id is not None:
            user_ids.add(ev.actor_user_id)

    names = _user_names(db, user_ids)
    today = datetime.now(UTC).date()
    return [_goal_out(g, events_by_goal[g.id], names, today) for g in goals]


@router.post(
    "/children/{child_id}/practice-goals",
    response_model=PracticeGoalOut,
    status_code=201,
)
def create_practice_goal(
    child_id: UUID,
    body: PracticeGoalCreateIn,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> PracticeGoalOut:
    """TH01: Create a learning goal with optional suggested game & follow-up date."""
    authorize_child(db, principal, child_id, Access.CLINICAL, request, roles=("therapist",))
    activity = _validate_published_activity(db, body.suggested_activity)

    now = datetime.now(UTC)
    goal = PracticeGoal(
        child_id=child_id,
        title=body.title,
        suggested_activity=activity,
        follow_up_date=body.follow_up_date,
        status="open",
        created_by=principal.user_id,
        updated_by=principal.user_id,
        created_at=now,
        updated_at=now,
    )
    db.add(goal)
    db.flush()
    event = PracticeGoalEvent(
        goal_id=goal.id,
        actor_user_id=principal.user_id,
        action="created",
        note=body.note,
        follow_up_date=body.follow_up_date,
        suggested_activity=activity,
    )
    db.add(event)
    db.commit()
    db.refresh(goal)
    db.refresh(event)

    names = _user_names(db, {principal.user_id} if principal.user_id is not None else set())
    return _goal_out(goal, [event], names, now.date())


@router.patch(
    "/children/{child_id}/practice-goals/{goal_id}",
    response_model=PracticeGoalOut,
)
def update_practice_goal(
    child_id: UUID,
    goal_id: UUID,
    body: PracticeGoalUpdateIn,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> PracticeGoalOut:
    """TH01: Update, mark reviewed, or reopen a practice goal while preserving history."""
    authorize_child(db, principal, child_id, Access.CLINICAL, request, roles=("therapist",))

    goal = db.scalar(
        select(PracticeGoal)
        .where(PracticeGoal.id == goal_id, PracticeGoal.child_id == child_id)
        .with_for_update()
    )
    if goal is None:
        raise HTTPException(status_code=404, detail="practice goal not found")

    fields = body.model_fields_set
    if "suggested_activity" in fields:
        goal.suggested_activity = _validate_published_activity(db, body.suggested_activity)
    if "title" in fields and body.title is not None:
        goal.title = body.title
    if "follow_up_date" in fields:
        goal.follow_up_date = body.follow_up_date

    now = datetime.now(UTC)
    action: GoalEventAction = "updated"
    if "status" in fields and body.status is not None and body.status != goal.status:
        goal.status = body.status
        if body.status == "reviewed":
            goal.reviewed_at = now
            action = "reviewed"
        else:
            goal.reviewed_at = None
            action = "reopened"

    goal.updated_by = principal.user_id
    goal.updated_at = now
    db.add(
        PracticeGoalEvent(
            goal_id=goal.id,
            actor_user_id=principal.user_id,
            action=action,
            note=body.note,
            follow_up_date=goal.follow_up_date,
            suggested_activity=goal.suggested_activity,
        )
    )
    db.commit()
    db.refresh(goal)

    event_rows = list(
        db.scalars(
            select(PracticeGoalEvent)
            .where(PracticeGoalEvent.goal_id == goal.id)
            .order_by(PracticeGoalEvent.created_at.desc(), PracticeGoalEvent.id.desc())
        ).all()
    )
    user_ids: set[UUID] = set()
    if goal.created_by is not None:
        user_ids.add(goal.created_by)
    if goal.updated_by is not None:
        user_ids.add(goal.updated_by)
    for ev in event_rows:
        if ev.actor_user_id is not None:
            user_ids.add(ev.actor_user_id)
    names = _user_names(db, user_ids)
    return _goal_out(goal, event_rows, names, now.date())


@router.get("/children/{child_id}/practice-notes", response_model=list[PracticeNoteOut])
def list_practice_notes(
    child_id: UUID,
    request: Request,
    status: NoteStatus | None = Query(default=None),
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> list[PracticeNoteOut]:
    """TH02: List therapist draft & shared practice notes for an authorized child."""
    authorize_child(db, principal, child_id, Access.CLINICAL, request, roles=("therapist",))

    stmt = (
        select(PracticeNote)
        .where(PracticeNote.child_id == child_id)
        .order_by(PracticeNote.updated_at.desc(), PracticeNote.id.desc())
    )
    if status is not None:
        stmt = stmt.where(PracticeNote.status == status)
    notes = list(db.scalars(stmt).all())
    if not notes:
        return []

    note_ids = [n.id for n in notes]
    event_rows = list(
        db.scalars(
            select(PracticeNoteEvent)
            .where(PracticeNoteEvent.note_id.in_(note_ids))
            .order_by(PracticeNoteEvent.created_at.desc(), PracticeNoteEvent.id.desc())
        ).all()
    )
    events_by_note: dict[UUID, list[PracticeNoteEvent]] = defaultdict(list)
    user_ids: set[UUID] = set()
    for n in notes:
        if n.author_user_id is not None:
            user_ids.add(n.author_user_id)
        if n.shared_by is not None:
            user_ids.add(n.shared_by)
    for ev in event_rows:
        events_by_note[ev.note_id].append(ev)
        if ev.actor_user_id is not None:
            user_ids.add(ev.actor_user_id)

    names = _user_names(db, user_ids)
    return [_note_out(n, events_by_note[n.id], names) for n in notes]


@router.post(
    "/children/{child_id}/practice-notes",
    response_model=PracticeNoteOut,
    status_code=201,
)
def create_practice_note(
    child_id: UUID,
    body: PracticeNoteCreateIn,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> PracticeNoteOut:
    """TH02: Create a private draft practice note (stays hidden from guardians until shared)."""
    authorize_child(db, principal, child_id, Access.CLINICAL, request, roles=("therapist",))
    activity = _validate_published_activity(db, body.activity)

    now = datetime.now(UTC)
    note = PracticeNote(
        child_id=child_id,
        activity=activity,
        what_helped=body.what_helped,
        try_next=body.try_next,
        status="draft",
        author_user_id=principal.user_id,
        created_at=now,
        updated_at=now,
    )
    db.add(note)
    db.flush()
    event = PracticeNoteEvent(
        note_id=note.id,
        actor_user_id=principal.user_id,
        action="created",
    )
    db.add(event)
    db.commit()
    db.refresh(note)
    db.refresh(event)

    names = _user_names(db, {principal.user_id} if principal.user_id is not None else set())
    return _note_out(note, [event], names)


@router.patch(
    "/children/{child_id}/practice-notes/{note_id}",
    response_model=PracticeNoteOut,
)
def update_practice_note_draft(
    child_id: UUID,
    note_id: UUID,
    body: PracticeNoteUpdateIn,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> PracticeNoteOut:
    """TH02: Edit an unshared draft practice note (shared notes are immutable)."""
    authorize_child(db, principal, child_id, Access.CLINICAL, request, roles=("therapist",))

    note = db.scalar(
        select(PracticeNote)
        .where(PracticeNote.id == note_id, PracticeNote.child_id == child_id)
        .with_for_update()
    )
    if note is None:
        raise HTTPException(status_code=404, detail="practice note not found")
    if note.status == "shared":
        raise HTTPException(status_code=409, detail="Shared practice notes cannot be edited.")

    fields = body.model_fields_set
    if "activity" in fields:
        note.activity = _validate_published_activity(db, body.activity)
    if "what_helped" in fields and body.what_helped is not None:
        note.what_helped = body.what_helped
    if "try_next" in fields and body.try_next is not None:
        note.try_next = body.try_next

    note.updated_at = datetime.now(UTC)
    db.add(
        PracticeNoteEvent(
            note_id=note.id,
            actor_user_id=principal.user_id,
            action="updated",
        )
    )
    db.commit()
    db.refresh(note)

    event_rows = list(
        db.scalars(
            select(PracticeNoteEvent)
            .where(PracticeNoteEvent.note_id == note.id)
            .order_by(PracticeNoteEvent.created_at.desc(), PracticeNoteEvent.id.desc())
        ).all()
    )
    user_ids: set[UUID] = set()
    if note.author_user_id is not None:
        user_ids.add(note.author_user_id)
    for ev in event_rows:
        if ev.actor_user_id is not None:
            user_ids.add(ev.actor_user_id)
    names = _user_names(db, user_ids)
    return _note_out(note, event_rows, names)


@router.post(
    "/children/{child_id}/practice-notes/{note_id}/share",
    response_model=PracticeNoteOut,
)
def share_practice_note(
    child_id: UUID,
    note_id: UUID,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> PracticeNoteOut:
    """TH02: Explicitly share a draft practice note with the child's guardian."""
    authorize_child(db, principal, child_id, Access.CLINICAL, request, roles=("therapist",))

    note = db.scalar(
        select(PracticeNote)
        .where(PracticeNote.id == note_id, PracticeNote.child_id == child_id)
        .with_for_update()
    )
    if note is None:
        raise HTTPException(status_code=404, detail="practice note not found")
    if note.status == "shared":
        raise HTTPException(status_code=409, detail="This practice note is already shared.")

    now = datetime.now(UTC)
    note.status = "shared"
    note.shared_by = principal.user_id
    note.shared_at = now
    note.updated_at = now
    db.add(
        PracticeNoteEvent(
            note_id=note.id,
            actor_user_id=principal.user_id,
            action="shared",
        )
    )
    db.commit()
    db.refresh(note)

    event_rows = list(
        db.scalars(
            select(PracticeNoteEvent)
            .where(PracticeNoteEvent.note_id == note.id)
            .order_by(PracticeNoteEvent.created_at.desc(), PracticeNoteEvent.id.desc())
        ).all()
    )
    user_ids: set[UUID] = set()
    if note.author_user_id is not None:
        user_ids.add(note.author_user_id)
    if note.shared_by is not None:
        user_ids.add(note.shared_by)
    for ev in event_rows:
        if ev.actor_user_id is not None:
            user_ids.add(ev.actor_user_id)
    names = _user_names(db, user_ids)
    return _note_out(note, event_rows, names)


@router.get(
    "/children/{child_id}/shared-practice-notes",
    response_model=list[SharedPracticeNoteOut],
)
def list_shared_practice_notes_for_guardian(
    child_id: UUID,
    request: Request,
    principal: Principal = Depends(current_principal),
    db: Session = Depends(get_db),
) -> list[SharedPracticeNoteOut]:
    """TH02: Guardian-only view of explicitly shared practice notes (never drafts or clinical flags)."""
    authorize_child(db, principal, child_id, Access.MANAGE, request, roles=("guardian",))
    return shared_notes_for_child(db, child_id)
