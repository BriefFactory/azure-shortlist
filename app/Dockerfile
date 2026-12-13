FROM python:3.12-slim
WORKDIR /app
COPY server.py index.html ./
USER 10001:10001
EXPOSE 8080
CMD ["python","-u","server.py"]
