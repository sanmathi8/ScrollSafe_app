from sqlalchemy import Column, Integer, String, Boolean, DateTime, Float
from database import Base
import datetime

class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String, index=True)
    email = Column(String, unique=True, index=True)
    hashed_password = Column(String)
    is_active = Column(Boolean, default=True)

class UsageSession(Base):
    __tablename__ = "usage_sessions"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer)
    package_name = Column(String)
    duration_seconds = Column(Integer)
    timestamp = Column(DateTime, default=datetime.datetime.utcnow)

class DailyStats(Base):
    __tablename__ = "daily_stats"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer)
    date = Column(String) # YYYY-MM-DD
    total_seconds = Column(Integer, default=0)
    unsafe_score = Column(Float, default=0.0)
    threat_count = Column(Integer, default=0)
    top_apps_json = Column(String, default="{}") # Store as JSON string

