# Stage 1: builder (usa una imagen con Flutter + Android/SDK; aquí para web build)
FROM ghcr.io/cirruslabs/flutter:stable AS builder

WORKDIR /app

# Copiamos todo el proyecto
COPY . /app

# Instala dependencias Dart/Flutter
RUN flutter pub get

# Build arg opcional para inyectar la API key en tiempo de build
ARG WEATHERAPI_KEY

# Compilar web en release, usando --dart-define si se pasa la key
RUN if [ -z "$WEATHERAPI_KEY" ]; then \
      flutter build web --release; \
    else \
      flutter build web --release --dart-define=WEATHERAPI_KEY=${WEATHERAPI_KEY}; \
    fi

# Stage 2: runtime (nginx)
FROM nginx:stable-alpine AS runner

# Copiamos la carpeta build/web generada por Flutter al html de nginx
COPY --from=builder /app/build/web /usr/share/nginx/html

# Exponer puerto 80
EXPOSE 80

# Comando por defecto
CMD ["nginx", "-g", "daemon off;"]
