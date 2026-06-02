from functools import lru_cache

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    environment: str = "development"

    # Azure AD B2C
    b2c_tenant_name: str
    b2c_client_id: str
    b2c_user_flow: str = "B2C_1_signupsignin"

    # Cosmos DB
    cosmos_endpoint: str
    cosmos_database: str = "snapinator"

    # Azure Blob Storage
    blob_account_url: str
    blob_snaps_container_prefix: str = "snaps"

    # Redis
    redis_url: str

    # Azure Notification Hubs
    notification_hub_name: str = ""
    notification_hub_connection_string: str = ""

    # Application Insights
    applicationinsights_connection_string: str = ""

    @field_validator("environment")
    @classmethod
    def validate_env(cls, v: str) -> str:
        assert v in {"development", "test", "production"}, f"Unknown environment: {v}"
        return v

    @property
    def is_production(self) -> bool:
        return self.environment == "production"

    @property
    def b2c_issuer(self) -> str:
        return (
            f"https://{self.b2c_tenant_name}.b2clogin.com/"
            f"{self.b2c_tenant_name}.onmicrosoft.com/"
            f"v2.0/"
        )

    @property
    def b2c_discovery_url(self) -> str:
        return (
            f"https://{self.b2c_tenant_name}.b2clogin.com/"
            f"{self.b2c_tenant_name}.onmicrosoft.com/"
            f"{self.b2c_user_flow}/v2.0/.well-known/openid-configuration"
        )


@lru_cache
def get_settings() -> Settings:
    return Settings()  # type: ignore[call-arg]
