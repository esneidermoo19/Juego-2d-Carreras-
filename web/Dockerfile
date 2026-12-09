FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY index.html icon.svg /usr/share/nginx/html/
COPY play/ /usr/share/nginx/html/play/
EXPOSE 80
