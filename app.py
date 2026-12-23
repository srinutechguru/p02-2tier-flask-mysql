import os
import pymysql
from flask import Flask, jsonify, redirect, render_template, request, url_for

app = Flask(__name__)

# ------------------------------------------------------------------------------
# Database Configuration (read strictly from environment variables)
# ------------------------------------------------------------------------------
DB_CONFIG = {
    "host": os.environ.get("MYSQL_HOST", "p02-mysql"),
    "port": int(os.environ.get("MYSQL_PORT", "3306")),
    "user": os.environ.get("MYSQL_USER", "flask_user"),
    "password": os.environ.get("MYSQL_PASSWORD", ""),
    "database": os.environ.get("MYSQL_DB", os.environ.get("MYSQL_DATABASE", "flask_db")),
    "connect_timeout": 5,
    "cursorclass": pymysql.cursors.DictCursor,
}


def get_db_connection():
    """Open a new MySQL connection using env-injected credentials."""
    return pymysql.connect(**DB_CONFIG)


def init_db():
    """Create the messages table automatically if it does not exist yet."""
    conn = get_db_connection()
    try:
        with conn.cursor() as cursor:
            cursor.execute(
                """
                CREATE TABLE IF NOT EXISTS messages (
                    id INT AUTO_INCREMENT PRIMARY KEY,
                    message VARCHAR(255) NOT NULL,
                    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
                )
                """
            )
        conn.commit()
    finally:
        conn.close()


# ------------------------------------------------------------------------------
# Routes
# ------------------------------------------------------------------------------
@app.route("/health", methods=["GET"])
def health():
    """Liveness/Readiness endpoint: verifies live MySQL connectivity."""
    try:
        conn = get_db_connection()
        with conn.cursor() as cursor:
            cursor.execute("SELECT 1")
        conn.close()
        return jsonify({"status": "UP", "database": "connected"}), 200
    except Exception as exc:
        return jsonify({"status": "DOWN", "error": str(exc)}), 503


@app.route("/", methods=["GET"])
def index():
    """Render all saved messages from MySQL."""
    error_msg = None
    messages = []
    try:
        init_db()
        conn = get_db_connection()
        with conn.cursor() as cursor:
            cursor.execute("SELECT id, message, created_at FROM messages ORDER BY id DESC")
            messages = cursor.fetchall()
        conn.close()
    except Exception as exc:
        error_msg = str(exc)

    return render_template("index.html", messages=messages, error=error_msg)


@app.route("/submit", methods=["POST"])
def submit():
    """Insert a new message into MySQL and redirect to home (or return JSON)."""
    new_message = request.form.get("new_message", "").strip()
    if not new_message:
        return jsonify({"error": "new_message cannot be empty"}), 400

    try:
        init_db()
        conn = get_db_connection()
        with conn.cursor() as cursor:
            cursor.execute("INSERT INTO messages (message) VALUES (%s)", (new_message,))
        conn.commit()
        conn.close()
    except Exception as exc:
        return jsonify({"status": "ERROR", "error": str(exc)}), 503

    # Return JSON for API/curl requests that accept JSON; redirect browsers to /
    if "application/json" in request.headers.get("Accept", ""):
        return jsonify({"status": "SAVED", "message": new_message}), 201
    return redirect(url_for("index"))


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
