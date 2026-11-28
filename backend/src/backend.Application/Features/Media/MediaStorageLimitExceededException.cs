namespace backend.Application.Features.Media;

public sealed class MediaStorageLimitExceededException()
    : Exception("The user's media storage limit has been reached.");
