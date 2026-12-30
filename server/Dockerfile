FROM node:24-bookworm-slim
WORKDIR /app
COPY --chown=node:node server.mjs climate.mjs battle382.mjs rooms382.mjs sqlite382.mjs battle.mjs presence.mjs quota.mjs rooms.mjs sqlite.mjs schema.sql directory.sql ./
COPY --chown=node:node public/ public/
COPY --chown=node:node blocks/ blocks/
RUN mkdir -p /app/state && chown node:node /app/state
USER node
ENV XIT_BIND=0.0.0.0 PORT=8787 XIT_DATA=/app/state
EXPOSE 8787
CMD ["node","server.mjs"]
