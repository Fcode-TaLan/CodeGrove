import 'package:codegrove/data/api/json_api/json_api_document.dart';
import 'package:codegrove/data/json/json_reader.dart';
import 'package:codegrove/data/model/forum_extensions.dart';
import 'package:codegrove/data/model/forum_info.dart';

import 'mapper_support.dart';

class ForumMapper {
  const ForumMapper();

  ForumInfo? document(JsonApiDocument document) {
    final resource = documentResource(document);
    if (resource == null || resource.type != 'forums') return null;
    final attrs = JsonReader(resource.attributes);
    return ForumInfo(
      url: attrs.string('baseUrl'),
      title: attrs.string('title'),
      description: attrs.string('description'),
      welcomeTitle: attrs.string('welcomeTitle'),
      welcomeMessage: attrs.string('welcomeMessage'),
      logoUrl: attrs.string('logoUrl'),
      canUpload: attrs.boolean('fof-upload.canUpload'),
      canSearchUsers: attrs.boolean('canSearchUsers'),
      extensions: ForumExtensionFlags.fromForumDocument(
        attrs,
        included: [
          for (final resource in document.included)
            (
              resource.type,
              resource.id,
              resource.attributes,
              resource.relationships,
            ),
        ],
      ),
    );
  }
}
