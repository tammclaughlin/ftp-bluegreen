# One image, three jobs. The first argument picks the job:
#   server      run vsftpd (the default)
#   sync        move uploaded files from the shared disk to S3
#   smoke-test  an FTP client that logs in, uploads a file and lists it
FROM public.ecr.aws/docker/library/debian:bookworm-slim

RUN apt-get update \
 && apt-get install -y --no-install-recommends vsftpd curl dnsutils procps awscli \
 && rm -rf /var/lib/apt/lists/*

COPY vsftpd.conf      /etc/vsftpd.conf
COPY vsftpd.user_list /etc/vsftpd.user_list
COPY --chmod=755 entrypoint.sh sync.sh smoke-test.sh /usr/local/bin/

# The version is baked in at build time so a running container can say
# which build it is:  docker build --build-arg VERSION=v2 ...
ARG VERSION=dev
ENV FTP_VERSION=${VERSION}

EXPOSE 21 64000-65000

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["server"]
