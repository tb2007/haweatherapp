FROM alpine:3.20
RUN apk add --no-cache ffmpeg curl bash tzdata jq fontconfig font-dejavu
# The weather overlay needs ffmpeg's ass filter; fail the build rather than every video rebuild
RUN ffmpeg -hide_banner -filters 2>/dev/null | grep -q ' ass '
COPY capture.sh /capture.sh
RUN chmod +x /capture.sh
CMD ["/capture.sh"]
