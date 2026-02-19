# Stage 1: Build Flutter Web
FROM ghcr.io/cirruslabs/flutter:stable AS build

WORKDIR /app

# Copy the entire frontend directory to satisfy relative path dependencies (../core, ../apps, etc.)
COPY . .

# Navigate to the main app directory
WORKDIR /app/main_login

# Get dependencies
RUN flutter pub get

# Build the web application
RUN flutter build web --release

# Stage 2: Serve with Nginx
FROM nginx:alpine

# Copy the build artifacts from the build stage
COPY --from=build /app/main_login/build/web /usr/share/nginx/html

# Expose port 80 (internal to the container network)
EXPOSE 80

# Start Nginx
CMD ["nginx", "-g", "daemon off;"]
