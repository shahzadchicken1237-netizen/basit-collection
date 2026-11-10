from functools import lru_cache

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    APP_NAME: str = "Basit Collection"
    DATABASE_URL: str = "postgresql+psycopg://basit:basit123@localhost:5432/basit_collection"

    # Security
    SECRET_KEY: str = "change-this-secret-key-in-production"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 60 * 24 * 30  # 30 din

    # Public URL of this backend (used for payment callbacks and image links)
    PUBLIC_BASE_URL: str = "http://localhost:8000"

    # First admin (created by seed script)
    ADMIN_EMAIL: str = "admin@basitcollection.pk"
    ADMIN_PASSWORD: str = "admin12345"

    # PayFast (Pakistan) - values from your PayFast merchant portal
    PAYFAST_MERCHANT_ID: str = ""
    PAYFAST_SECURED_KEY: str = ""
    PAYFAST_MERCHANT_NAME: str = "Basit Collection"
    # UAT (testing) URLs. Change to live URLs given by PayFast after approval.
    PAYFAST_TOKEN_URL: str = "https://ipguat.apps.net.pk/Ecommerce/api/Transaction/GetAccessToken"
    PAYFAST_POST_URL: str = "https://ipguat.apps.net.pk/Ecommerce/api/Transaction/PostTransaction"

    # Card / Google Pay: by default routed through PayFast's hosted card page.
    CARD_PROVIDER: str = "payfast"

    # Jab tak PayFast keys nahi lagti, ek "demo payment" page dikhaya jata hai
    # taake app ka poora flow test ho sake. LIVE server par isay False karein.
    PAYMENT_DEMO_MODE: bool = True

    MAX_UPLOAD_MB: int = 5

    # Cloudinary (tasveerein online rakhne ke liye). Khaali = server ke uploads/ folder mein.
    # Render jaise free servers par uploads/ folder restart par mit jata hai, is liye
    # live server par ye zaroor lagayein.
    CLOUDINARY_CLOUD_NAME: str = ""
    CLOUDINARY_API_KEY: str = ""
    CLOUDINARY_API_SECRET: str = ""
    CLOUDINARY_FOLDER: str = "basit-collection"

    @field_validator("DATABASE_URL")
    @classmethod
    def _psycopg_driver(cls, v: str) -> str:
        """Neon/Render jo 'postgresql://...' dete hain, usay psycopg driver wala bana do."""
        v = v.strip()
        for prefix in ("postgres://", "postgresql://"):
            if v.startswith(prefix):
                return "postgresql+psycopg://" + v[len(prefix):]
        return v


@lru_cache
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
