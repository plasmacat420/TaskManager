FROM node:20-alpine as build
WORKDIR /app
COPY package.json package-lock.json* ./
# Use legacy-peer-deps to avoid dependency resolution conflicts inside Docker build
RUN npm install --legacy-peer-deps
COPY . .
RUN npm run build

FROM nginx:alpine
COPY --from=build /app/dist /usr/share/nginx/html
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
