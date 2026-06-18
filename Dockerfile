FROM node:20-alpine
WORKDIR /app

# Install deps first for better layer caching
COPY package.json ./
RUN npm install

# Build the Next.js app
COPY . .
RUN npm run build

EXPOSE 3000
ENV PORT=3000
ENV HOSTNAME=0.0.0.0
CMD ["npm", "start"]
