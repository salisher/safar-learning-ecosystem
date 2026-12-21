from pathlib import Path

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict

_REPO_ROOT = Path(__file__).resolve().parents[2]
_BACKEND_DIR = Path(__file__).resolve().parents[1]


class Settings(BaseSettings):
    # Load repo-root .env first, then backend/.env if present; process env vars always win.
    model_config = SettingsConfigDict(
        env_file=(_REPO_ROOT / ".env", _BACKEND_DIR / ".env"),
        extra="ignore",
    )

    env: str = "development"
    school_search_min_length: int = Field(default=3, ge=3)
    school_search_limit: int = Field(default=20, ge=1, le=20)
    database_url: str = "postgresql+psycopg://learning:learning@localhost:5432/learning_ecosystem"

    minio_endpoint: str = "localhost:9000"
    minio_root_user: str = "minioadmin"
    minio_root_password: str = "minioadmin"
    minio_bucket: str = "media"

    jwt_secret: str = "dev-only-secret-change-me-for-any-real-deployment"
    # The app renews access tokens with a refresh token
    # (POST /auth/refresh), which rotates on every use and lasts refresh_ttl_days.
    token_ttl_hours: int = 12
    refresh_ttl_days: int = 90
    otp_ttl_minutes: int = 5
    otp_max_attempts: int = 5
    # At most this many codes per phone in any 10-minute window.
    otp_max_requests: int = 3
    # "log": print codes to the server log (development only). A real SMS provider is
    # still to be chosen; until then production refuses to send codes.
    sms_provider: str = "log"

    # Browser origins allowed to call the API (the Flutter web dashboards, D5), comma-
    # separated. In development any localhost / 127.0.0.1 port is also allowed, since
    # `flutter run -d chrome` picks a random port.
    cors_origins: str = ""

    # Tutor (decision log 2026-09-29: behind a feature flag, adults first).
    tutor_enabled: bool = False
    # The confidence_builder module trial (adults first), on top of tutor_enabled.
    tutor_confidence_trial: bool = False
    # "fake" (development only) or "bedrock" (D8). Model ids are set per deployment.
    llm_provider: str = "fake"
    bedrock_region: str = "us-east-1"
    bedrock_model_id: str = ""
    tutor_max_output_tokens: int = 300
    tutor_history_turns: int = 12
    # [DP] placeholders until the adult trial and Phase 0 input set real limits.
    tutor_max_turns_per_conversation: int = 30
    tutor_max_turns_per_day: int = 60
    # Run the model classifier on input and the model judge on output (in addition to
    # the fixed rules). Turn off only for tests that count model calls.
    tutor_llm_safety_checks: bool = True

    @property
    def access_token_ttl_seconds(self) -> int:
        return self.token_ttl_hours * 3600

    @property
    def is_development(self) -> bool:
        return self.env == "development"


settings = Settings()
