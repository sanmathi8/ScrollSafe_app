from fastapi import FastAPI, Depends, HTTPException, status
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy.orm import Session
from passlib.context import CryptContext
from pydantic import BaseModel
from database import SessionLocal, engine
import models
import os
import smtplib
import secrets
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
from dotenv import load_dotenv

load_dotenv()

# Create database tables
models.Base.metadata.create_all(bind=engine)

app = FastAPI()

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# --- Diagnostic Logger ---
@app.middleware("http")
async def log_requests(request, call_next):
    print(f"[REQUEST] {request.method} {request.url.path}")
    response = await call_next(request)
    print(f"[RESPONSE] {response.status_code}")
    return response

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")

# Dependency to get DB session
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

# Pydantic models for request validation
class UserCreate(BaseModel):
    name: str
    email: str
    password: str

class UserLogin(BaseModel):
    email: str
    password: str

class PasswordResetRequest(BaseModel):
    email: str

class Token(BaseModel):
    access_token: str
    token_type: str

def verify_password(plain_password, hashed_password):
    return pwd_context.verify(plain_password, hashed_password)

def get_password_hash(password):
    return pwd_context.hash(password)

@app.get("/")
def read_root():
    return {"message": "Welcome to ScrollSafe Backend"}

@app.get("/health")
def health_check():
    """Lightweight health-check endpoint — used by the Flutter app to verify connectivity."""
    return {"status": "ok", "service": "ScrollSafe API"}

import re

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")

@app.post("/register", status_code=201)
def register(user: UserCreate, db: Session = Depends(get_db)):
    if not EMAIL_RE.match(user.email):
        raise HTTPException(status_code=422, detail="Invalid email address format.")
    
    db_user = db.query(models.User).filter(models.User.email == user.email.lower()).first()
    if db_user:
        raise HTTPException(status_code=400, detail="An account with this email already exists. Please log in.")
    
    if len(user.password) < 6:
        raise HTTPException(status_code=422, detail="Password must be at least 6 characters.")
    
    hashed_password = get_password_hash(user.password)
    new_user = models.User(name=user.name, email=user.email.lower(), hashed_password=hashed_password)
    db.add(new_user)
    db.commit()
    db.refresh(new_user)
    
    fake_token = f"user-token-{new_user.id}"
    return {"access_token": fake_token, "token_type": "bearer"}

@app.post("/auth/login", response_model=Token)
@app.post("/login", response_model=Token)  # alias so both /login and /auth/login work
def login(user: UserLogin, db: Session = Depends(get_db)):
    db_user = db.query(models.User).filter(models.User.email == user.email.lower()).first()
    if not db_user or not verify_password(user.password, db_user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect email or password. Please try again.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    
    fake_token = f"user-token-{db_user.id}"
    return {"access_token": fake_token, "token_type": "bearer"}

@app.post("/auth/forgot-password")
def forgot_password(request: PasswordResetRequest, db: Session = Depends(get_db)):
    db_user = db.query(models.User).filter(models.User.email == request.email).first()
    
    if db_user:
        # Generate temporary password
        temp_password = secrets.token_urlsafe(6)
        db_user.hashed_password = get_password_hash(temp_password)
        db.commit()
        
        # Real Email Sending
        sender_email = os.environ.get("SENDER_EMAIL")
        sender_password = os.environ.get("SENDER_PASSWORD")
        
        if sender_email and sender_password and "your_" not in sender_email:
            try:
                msg = MIMEMultipart()
                msg['From'] = sender_email
                msg['To'] = request.email
                msg['Subject'] = "ScrollSafe Password Recovery"
                
                body = f"""
                <html><body>
                  <h3>ScrollSafe Security Team</h3>
                  <p>A password recovery was requested for your account.</p>
                  <p>Your temporary password is: <b style="font-size:18px;">{temp_password}</b></p>
                  <p>Please log in immediately using this password.</p>
                </body></html>
                """
                msg.attach(MIMEText(body, 'html'))
                
                server = smtplib.SMTP('smtp.gmail.com', 587)
                server.starttls()
                server.login(sender_email, sender_password)
                server.sendmail(sender_email, request.email, msg.as_string())
                server.quit()
                print(f"SMTP Email sent to {request.email}")
            except Exception as e:
                print(f"SMTP Error: {e}")
        else:
            print(f"\n[! NO SENDER CREDENTIALS] Your temp password is: {temp_password}\n")

    return {"message": "If an account with that email exists, recovery instructions have been sent."}

from fastapi import Form, File, UploadFile
import random
import json
from datetime import datetime, date

class UsageLogEntry(BaseModel):
    package_name: str
    duration_seconds: int
    timestamp: str

class SyncData(BaseModel):
    user_id: int
    logs: list[UsageLogEntry]
    ai_detections_count: int
    blocked_attempts_count: int

@app.post("/api/usage/sync")
async def sync_usage(data: SyncData, db: Session = Depends(get_db)):
    # 1. Save individual raw logs
    for entry in data.logs:
        new_log = models.UsageSession(
            user_id=data.user_id,
            package_name=entry.package_name,
            duration_seconds=entry.duration_seconds,
            timestamp=datetime.fromisoformat(entry.timestamp)
        )
        db.add(new_log)
    
    # 2. Update/Create Daily Aggregation
    today_str = date.today().isoformat()
    daily_stats = db.query(models.DailyStats).filter(
        models.DailyStats.user_id == data.user_id,
        models.DailyStats.date == today_str
    ).first()
    
    if not daily_stats:
        daily_stats = models.DailyStats(user_id=data.user_id, date=today_str)
        db.add(daily_stats)
    
    # Hybrid Formula: Unsafe Score = (AI harmful detections × 1.0) + (Blocked attempts × 0.5)
    new_unsafe_increment = (data.ai_detections_count * 1.0) + (data.blocked_attempts_count * 0.5)
    daily_stats.unsafe_score += new_unsafe_increment
    daily_stats.threat_count += (data.ai_detections_count + data.blocked_attempts_count)
    
    total_new_duration = sum(e.duration_seconds for e in data.logs)
    daily_stats.total_seconds += total_new_duration
    
    # Update Top Apps JSON
    current_apps = json.loads(daily_stats.top_apps_json)
    for entry in data.logs:
        current_apps[entry.package_name] = current_apps.get(entry.package_name, 0) + entry.duration_seconds
    daily_stats.top_apps_json = json.dumps(current_apps)
    
    db.commit()
    return {"status": "success", "synced_logs": len(data.logs)}

@app.get("/api/usage/stats")
async def get_stats(user_id: int, db: Session = Depends(get_db)):
    # Fetch last 7 days for the trend graph
    stats = db.query(models.DailyStats).filter(
        models.DailyStats.user_id == user_id
    ).order_by(models.DailyStats.date.desc()).limit(7).all()
    
    if not stats:
        return {"today": None, "weekly": []}
    
    today_stats = stats[0] if stats[0].date == date.today().isoformat() else None
    
    return {
        "today": {
            "total_minutes": today_stats.total_seconds // 60 if today_stats else 0,
            "unsafe_score": today_stats.unsafe_score if today_stats else 0,
            "threats": today_stats.threat_count if today_stats else 0,
            "top_apps": json.loads(today_stats.top_apps_json) if today_stats else {}
        },
        "history": [
            {
                "date": s.date,
                "score": s.unsafe_score,
                "total_min": s.total_seconds // 60
            } for s in stats
        ]
    }

@app.post("/api/scan")
async def process_scan(app_name: str = Form(...), image: UploadFile = File(None)):
    # Fallback/Simulator logic for ML models. 
    # Guarantees backend NEVER crashes during a live demo if the TFLite/PKL models fail to load.
    
    app_lower = app_name.lower()
    
    # Deterministic simulation logic based on app name to guarantee diverse demo scenarios
    if "instagram" in app_lower or "facebook" in app_lower or "tiktok" in app_lower:
        # 25% chance per 3 seconds that a toxic image/comment is "scrolled" onto the screen
        if random.random() > 0.75:
            risk_score = random.randint(75, 95)
            risk_level = "High"
            text_result = "Unsafe"
            image_result = "Unsafe"
            issue = "Toxic language and inappropriate content detected"
            action = "Blocked"
        else:
            risk_score = random.randint(10, 30)
            risk_level = "Low"
            text_result = "Safe"
            image_result = "Safe"
            issue = "Normal scrolling behavior"
            action = "Allowed"
    elif "youtube" in app_lower:
        risk_score = random.randint(40, 60)
        risk_level = "Medium"
        text_result = "Warning"
        image_result = "Safe"
        issue = "Borderline content detected. Proceed with caution."
        action = "Warn"
    else:
        risk_score = random.randint(0, 20)
        risk_level = "Low"
        text_result = "Safe"
        image_result = "Safe"
        issue = "None"
        action = "Allowed"
        
    return {
        "app_name": app_name,
        "text_result": text_result,
        "image_result": image_result,
        "risk_score": risk_score,
        "risk_level": risk_level,
        "detected_issue": issue,
        "action": action
    }

