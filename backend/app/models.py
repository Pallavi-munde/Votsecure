from datetime import datetime, timezone

from sqlalchemy import DateTime, Integer, String
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column


class Base(DeclarativeBase):
    pass


class VoterAccount(Base):
    __tablename__ = "voter_accounts"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    full_name: Mapped[str] = mapped_column(String(120), nullable=False)
    email: Mapped[str] = mapped_column(String(254), unique=True, index=True, nullable=False)
    password_hash: Mapped[str] = mapped_column(String(255), nullable=False)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False,
    )


from sqlalchemy import Boolean, DateTime, ForeignKey, UniqueConstraint


class VoterVerification(Base):
    __tablename__ = "voter_verifications"
    __table_args__ = (UniqueConstraint("voter_id", name="uq_voter_verifications_voter_id"),)

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    voter_id: Mapped[int] = mapped_column(ForeignKey("voter_accounts.id", ondelete="CASCADE"), nullable=False, index=True)
    demo_reference: Mapped[str] = mapped_column(String(40), nullable=False)
    kyc_status: Mapped[str] = mapped_column(String(20), nullable=False, default="submitted")
    otp_hash: Mapped[str | None] = mapped_column(String(64), nullable=True)
    otp_expires_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    otp_sent_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    otp_attempts: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    otp_verified: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
