from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import or_, select
from sqlalchemy.orm import Session

from ..database import get_db
from ..deps import get_current_user
from ..models import User
from ..schemas import LoginIn, ProfileUpdate, RegisterIn, TokenOut, UserOut
from ..security import create_access_token, hash_password, verify_password

router = APIRouter(prefix="/auth", tags=["Auth"])


@router.post("/register", response_model=TokenOut, status_code=201)
def register(data: RegisterIn, db: Session = Depends(get_db)):
    email = data.email.lower() if data.email else None
    conds = [User.phone == data.phone] + ([User.email == email] if email else [])
    if db.scalar(select(User).where(or_(*conds))):
        raise HTTPException(400, "This phone number or email is already registered")
    user = User(name=data.name.strip(), phone=data.phone, email=email, password_hash=hash_password(data.password))
    db.add(user)
    db.commit()
    db.refresh(user)
    return TokenOut(access_token=create_access_token(user.id), user=UserOut.model_validate(user))


@router.post("/login", response_model=TokenOut)
def login(data: LoginIn, db: Session = Depends(get_db)):
    login = data.login.strip()
    if "@" in login:
        user = db.scalar(select(User).where(User.email == login.lower()))
    else:
        phone = "".join(c for c in login if c.isdigit() or c == "+")
        user = db.scalar(select(User).where(User.phone == phone))
    if user is None or not verify_password(data.password, user.password_hash):
        raise HTTPException(400, "Incorrect phone/email or password")
    if not user.is_active:
        raise HTTPException(403, "This account has been disabled")
    return TokenOut(access_token=create_access_token(user.id), user=UserOut.model_validate(user))


@router.get("/me", response_model=UserOut)
def me(user: User = Depends(get_current_user)):
    return user


@router.patch("/me", response_model=UserOut)
def update_me(data: ProfileUpdate, user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    if data.name:
        user.name = data.name.strip()
    if data.email:
        email = data.email.lower()
        taken = db.scalar(select(User).where(User.email == email, User.id != user.id))
        if taken:
            raise HTTPException(400, "This email is already used by another account")
        user.email = email
    db.commit()
    return user


@router.delete("/me", status_code=204)
def delete_me(user: User = Depends(get_current_user), db: Session = Depends(get_db)):
    """Google Play policy: users must be able to delete their account from the app."""
    user.is_active = False
    user.name = "Deleted User"
    user.phone = None
    user.email = None
    db.commit()
