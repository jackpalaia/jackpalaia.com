FROM node:24.24.0-alpine@sha256:deb5d6677935319519001805859a80efb24b45a7e9e291f574809f3b938eba6f AS deps
WORKDIR /website/frontend
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci

FROM node:24.24.0-alpine@sha256:deb5d6677935319519001805859a80efb24b45a7e9e291f574809f3b938eba6f AS frontend
WORKDIR /website/frontend
COPY --from=deps /website/frontend/node_modules ./node_modules
# public/ is copied into the final image instead, so editing it does not rerun the build.
COPY frontend/.eslintrc.json frontend/next.config.js frontend/package.json frontend/tsconfig.json ./
COPY frontend/app ./app
RUN npm run build

FROM lukemathwalker/cargo-chef:0.1.79-rust-1.100.1-bookworm@sha256:6d9504e5ce87e572bfd4f624899d3179c00206b2e7b02d9e03c332c6a17d384b AS chef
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
COPY frontend/public /website/frontend/out
# The host's ./data directory must be owned by this uid.
USER 10001:10001
EXPOSE 3000
CMD ["./backend"]
