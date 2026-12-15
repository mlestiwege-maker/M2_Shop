import '../config/api_config.dart';

class CategoryImageResolver {
  static String resolveProductImage({
    required String? rawImageUrl,
    required String? category,
  }) {
    final raw = (rawImageUrl ?? '').trim();
    final hasImage = raw.isNotEmpty && raw.toLowerCase() != 'null';

    if (!hasImage) {
      return '';
    }

    final isFullUrl = raw.startsWith('http://') || raw.startsWith('https://');
    if (isFullUrl) return raw;

    return '${ApiConfig.imageBaseUrl}/$raw';
  }
}
