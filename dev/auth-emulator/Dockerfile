FROM node:22-bookworm-slim
RUN npm install --global firebase-tools@14.25.1
WORKDIR /home/node
COPY firebase.json .
RUN mkdir state && chown node:node state
USER node
CMD ["sh", "-c", "exec firebase emulators:start --only auth --project \"${FIREBASE_PROJECT_ID:?Set FIREBASE_PROJECT_ID}\" --import ./state/snapshot --export-on-exit ./state/snapshot"]
