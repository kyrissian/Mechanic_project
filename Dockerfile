# Dockerfile for the Mechanic Shop API
#
# This is the recipe Docker follows to build a container image of the API.
# It starts from an official, slim Python image, installs the libraries in
# requirements.txt, copies in the project code, and starts the app with
# gunicorn, the same production server Render uses (see flask_app.py).

# Start from the official Python image. Python 3.12 is used instead of 3.14
# because it is the more widely supported version for libraries like
# psycopg2, which keeps the build reliable.
FROM python:3.12-slim

# Don't write .pyc cache files, and print logs immediately instead of
# buffering them, so container logs show up in real time.
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# All of the app's files live in /app inside the container.
WORKDIR /app

# Copy requirements.txt by itself first and install the libraries. Docker
# caches this step, so later rebuilds skip the slow install unless
# requirements.txt has changed.
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Now copy in the rest of the project code.
COPY . .

# The API listens on port 8000 inside the container.
EXPOSE 8000

# Start the API with gunicorn, serving the `app` object from flask_app.py.
# 0.0.0.0 makes it reachable from outside the container.
CMD ["gunicorn", "--bind", "0.0.0.0:8000", "flask_app:app"]
