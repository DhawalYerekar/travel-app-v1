FROM nginx:1.27-alpine

# Default for docker-compose; Kubernetes overrides this via the Helm chart
ENV BACKEND_URL=http://backend:5000

COPY default.conf.template /etc/nginx/templates/default.conf.template
COPY index.html app.js style.css /usr/share/nginx/html/

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1/ || exit 1
