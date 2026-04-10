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

@app.post("/register", response_model=Token)
def register(user: UserCreate, db: Session = Depends(get_db)):
    db_user = db.query(models.User).filter(models.User.email == user.email).first()
    if db_user:
        raise HTTPException(status_code=400, detail="Email already registered")
    
    hashed_password = get_password_hash(user.password)
    new_user = models.User(name=user.name, email=user.email, hashed_password=hashed_password)
    db.add(new_user)
    db.commit()
    db.refresh(new_user)
    
    # Using a simple deterministic token for this phase
    fake_token = f"user-token-{new_user.id}"
    return {"access_token": fake_token, "token_type": "bearer"}

@app.post("/auth/login", response_model=Token)
def login(user: UserLogin, db: Session = Depends(get_db)):
    db_user = db.query(models.User).filter(models.User.email == user.email).first()
    if not db_user or not verify_password(user.password, db_user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect email or password",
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
