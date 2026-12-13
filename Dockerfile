FROM node:24-alpine AS deps
WORKDIR /website/frontend
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci

FROM node:24-alpine AS frontend
WORKDIR /website/frontend
COPY --from=deps /website/frontend/node_modules ./node_modules
COPY frontend ./
RUN npm run build

FROM lukemathwalker/cargo-chef:latest-rust-1-bookworm AS chef
WORKDIR /website/backend

FROM chef AS planner
COPY backend ./
RUN cargo chef prepare --recipe-path recipe.json

FROM chef AS backend
COPY --from=planner /website/backend/recipe.json recipe.json
RUN cargo chef cook --release --recipe-path recipe.json
COPY backend ./
RUN cargo build --release

FROM debian:bookworm-slim
WORKDIR /website/backend
COPY --from=frontend /website/frontend/out /website/frontend/out
COPY --from=backend /website/backend/target/release/backend ./backend
# The host's ./data directory must be owned by this uid.
USER 10001:10001
EXPOSE 3000
CMD ["./backend"]
