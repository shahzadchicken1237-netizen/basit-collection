"""Basit Collection ka apna Admin Panel (/admin).

Server-rendered (Jinja2) pages, apna CSS/JS (koi CDN nahi), session login aur
CSRF hifazat. Purane sqladmin panel ki jagah.
"""

from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles
from starlette.exceptions import HTTPException as StarletteHTTPException
from starlette.middleware.sessions import SessionMiddleware

from ..config import settings
from .core import HERE, AdminRequired, render
from .routes import router


def setup_admin(app: FastAPI) -> None:
    app.add_middleware(
        SessionMiddleware,
        secret_key=settings.SECRET_KEY,
        session_cookie="bc_admin",
        max_age=60 * 60 * 24 * 7,  # 7 din
        same_site="lax",
        https_only=settings.PUBLIC_BASE_URL.startswith("https"),
    )
    app.mount("/admin/static", StaticFiles(directory=HERE / "static"), name="admin_static")
    app.include_router(router)

    @app.exception_handler(AdminRequired)
    async def _login_redirect(request: Request, exc: AdminRequired):
        if request.method != "GET":
            return JSONResponse({"error": "Please log in again"}, status_code=401)
        return RedirectResponse(f"/admin/login?next={exc.next_url}", status_code=303)

    default_handler = app.exception_handlers.get(StarletteHTTPException)

    @app.exception_handler(StarletteHTTPException)
    async def _admin_errors(request: Request, exc: StarletteHTTPException):
        # Admin pages par khoobsurat error page; baqi API ka JSON jawab waisa hi
        if request.url.path.startswith("/admin") and "application/json" not in request.headers.get("accept", ""):
            if request.headers.get("x-requested-with") != "fetch":
                return render(request, "error.html", status_code=exc.status_code, code=exc.status_code,
                              message=exc.detail if isinstance(exc.detail, str) else "Something went wrong")
        if default_handler:
            return await default_handler(request, exc)
        return JSONResponse({"detail": exc.detail}, status_code=exc.status_code)


__all__ = ["setup_admin", "HTTPException"]
