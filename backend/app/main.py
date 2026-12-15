from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api import (
    activity_runs,
    admin,
    admin_audit,
    assignments,
    auth,
    care_team,
    catalog,
    children,
    classes,
    content_review,
    events,
    health,
    history,
    me,
    media,
    notices,
    onboarding,
    plans,
    practice_review,
    profile,
    reviews,
    scoring,
    sessions,
    speech,
    support_signals,
    teacher_extensions,
    therapist_extensions,
    today,
    tutor,
)
from app.auth.tokens import check_secret_configured
from app.config import settings
from app.request_id import REQUEST_ID_HEADER, RequestIdMiddleware
from app.storage import ensure_bucket_exists


@asynccontextmanager
async def lifespan(_app: FastAPI) -> AsyncIterator[None]:
    check_secret_configured()
    ensure_bucket_exists()
    yield


app = FastAPI(title="Learning Ecosystem API", version="0.1.0", lifespan=lifespan)

# Auth is a bearer header, never a cookie, so credentials stay off.
app.add_middleware(RequestIdMiddleware)
app.add_middleware(
    CORSMiddleware,
    allow_origins=[o.strip() for o in settings.cors_origins.split(",") if o.strip()],
    allow_origin_regex=(
        r"^http://(localhost|127\.0\.0\.1)(:\d+)?$" if settings.is_development else None
    ),
    allow_methods=["*"],
    allow_headers=["Authorization", "Content-Type", "Idempotency-Key", REQUEST_ID_HEADER],
    expose_headers=[REQUEST_ID_HEADER],
    allow_credentials=False,
    max_age=600,
)

app.include_router(health.router)
app.include_router(auth.router)
app.include_router(admin.router)
app.include_router(assignments.router)
app.include_router(catalog.router)
app.include_router(care_team.router)
app.include_router(events.router)
app.include_router(profile.router)
app.include_router(plans.router)
app.include_router(practice_review.router)
app.include_router(scoring.router)
app.include_router(onboarding.router)
app.include_router(children.router)
app.include_router(classes.router)
app.include_router(history.router)
app.include_router(me.router)
app.include_router(sessions.router)
app.include_router(activity_runs.router)
app.include_router(today.router)
app.include_router(media.router)
app.include_router(speech.router)
app.include_router(support_signals.router)
app.include_router(tutor.router)
app.include_router(notices.router)
app.include_router(reviews.router)
app.include_router(admin_audit.router)
app.include_router(content_review.router)
app.include_router(teacher_extensions.router)
app.include_router(therapist_extensions.router)
