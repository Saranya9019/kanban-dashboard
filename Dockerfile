# Stage 1: Build Stage
FROM node:22-alpine AS build

WORKDIR /app

# Update Alpine packages
RUN apk upgrade --no-cache

COPY package*.json ./
RUN npm ci

COPY . .
RUN npm run build


# Stage 2: Secure Runtime Stage
FROM nginx:alpine AS runtime

# Update Alpine packages to patched versions
RUN apk upgrade --no-cache

# Remove default Nginx configuration
RUN rm -f /etc/nginx/conf.d/default.conf

# Create non-root user
RUN addgroup -S appgroup && \
    adduser -S appuser -G appgroup

# Copy custom Nginx configuration
COPY nginx.conf /etc/nginx/nginx.conf

# Copy only built artifacts
COPY --from=build /app/dist /usr/share/nginx/html

# Set permissions for non-root user
RUN chown -R appuser:appgroup /usr/share/nginx/html

# Use non-root user
USER appuser

# Expose application port
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=5s \
    --start-period=10s --retries=3 \
    CMD wget -q -O /dev/null http://127.0.0.1:8080/ || exit 1

# Start Nginx
CMD ["nginx", "-g", "daemon off;"]
