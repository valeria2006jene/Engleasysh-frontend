class AudioChunk {
  final String sessionId;
  final int chunkId;
  final String filePath;
  final Duration duration;

  const AudioChunk({
    required this.sessionId,
    required this.chunkId,
    required this.filePath,
    required this.duration,
  });
}