FROM node:22-alpine AS build

WORKDIR /app/frontend
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci

COPY frontend/ ./
ARG VITE_API_URL=/api
ENV VITE_API_URL=$VITE_API_URL
RUN npm run build

FROM nginx:1.27-alpine

COPY --from=build /app/frontend/dist /usr/share/nginx/html
COPY docker/nginx/http.conf.template /etc/nginx/vat-ai/http.conf.template
COPY docker/nginx/https.conf.template /etc/nginx/vat-ai/https.conf.template
COPY docker/nginx/entrypoint.sh /usr/local/bin/vat-ai-nginx-entrypoint.sh
RUN chmod +x /usr/local/bin/vat-ai-nginx-entrypoint.sh \
    && rm -f /etc/nginx/conf.d/default.conf

EXPOSE 80 443

ENTRYPOINT ["/usr/local/bin/vat-ai-nginx-entrypoint.sh"]
