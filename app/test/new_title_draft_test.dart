import 'package:flutter_test/flutter_test.dart';
import 'package:movietracker/new_title/new_title_draft.dart';
import 'package:movietracker_core/movietracker_core.dart';

void main() {
  test('a draft is the same after reading it', () {
    final draft = NewTitleDraft(
      type: MediaType.series,
      status: MediaStatus.awaitingEpisodes,
      favorite: true,
      tags: const ['sea', '"quoted"'],
      texts: const {
        ItemField.title: ' 映画 🎬',
        ItemField.details: 'two\nlines',
        ItemField.releaseDate: 'tomorrow',
      },
      typedOn: {ItemField.releaseDate: Day(2026, 12, 29)},
    );
    final read = NewTitleDraft.tryDecode(draft.encode())!;

    expect(read.encode(), draft.encode());
    expect(read.type, draft.type);
    expect(read.status, draft.status);
    expect(read.favorite, isTrue);
    expect(read.tags, draft.tags);
    expect(read.texts, draft.texts);
    expect(read.typedOn, draft.typedOn);
  });

  test('type and status alone are not worth keeping', () {
    const type = MediaType.series;
    for (final (draft, isFilled) in const [
      (NewTitleDraft(type: type, status: MediaStatus.paused), false),
      (NewTitleDraft(type: type, favorite: true), true),
      (NewTitleDraft(type: type, tags: ['sea']), true),
      (NewTitleDraft(type: type, texts: {ItemField.note: 'x'}), true),
      // A day that was there at first and has been removed.
      (NewTitleDraft(type: type, texts: {ItemField.completedOn: ''}), true),
    ]) {
      expect(draft.isFilled, isFilled, reason: draft.encode());
    }
  });

  test('ignores what nobody can read', () {
    const rest = '"status":"watchlist","favorite":false,"tags":[],"typedOn":{}';
    for (final text in [
      null,
      '',
      '[]',
      '{}',
      '{"type":"opera",$rest,"texts":{}}',
      '{"type":"movie",$rest}',
      '{"type":"movie",$rest,"texts":{"title":1}}',
      '{"type":"movie",$rest,"texts":{"smell":"good"}}',
      '{"type":"movie",$rest,"texts":{},"typedOn":{"releaseDate":"soon"}}',
    ]) {
      expect(NewTitleDraft.tryDecode(text), isNull, reason: text);
    }
  });
}
