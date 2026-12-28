import 'dart:async';

import 'package:bookswap/notifications/push_registration.dart';
import 'package:bookswap/notifications/push_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_push.dart';

void main() {
  late FakePushService service;
  late FakePushTokenStore store;
  late StreamController<String?> uids;

  setUp(() {
    service = FakePushService();
    store = FakePushTokenStore();
    uids = StreamController<String?>();
  });

  PushRegistration start({String? uid}) {
    final push = PushRegistration(
      service: service,
      store: store,
      uidChanges: uids.stream,
      initialUid: uid,
    );
    addTearDown(push.dispose);
    return push;
  }

  test('saves the token after sign-in', () async {
    start();
    await pumpEventQueue();
    expect(store.tokens, isEmpty);

    uids.add('user_1');
    await pumpEventQueue();
    expect(store.tokens['user_1'], {'token_1'});
  });

  test('saves the token of a user who is already signed in', () async {
    start(uid: 'user_1');
    await pumpEventQueue();
    expect(store.tokens['user_1'], {'token_1'});
  });

  test('saves nothing if the user refuses notifications', () async {
    service.allowed = false;
    start(uid: 'user_1');
    await pumpEventQueue();
    expect(store.tokens, isEmpty);
  });

  test('replaces the token when FCM changes it', () async {
    start(uid: 'user_1');
    await pumpEventQueue();
    service.tokens.add('token_2');
    await pumpEventQueue();
    expect(store.tokens['user_1'], {'token_2'});
  });

  test('removes the token at sign-out', () async {
    final push = start(uid: 'user_1');
    await pumpEventQueue();
    await push.unregister();
    expect(store.tokens['user_1'], isEmpty);
    expect(service.deleted, isTrue);

    // A new token after sign-out belongs to nobody.
    service.tokens.add('token_2');
    await pumpEventQueue();
    expect(store.tokens['user_1'], isEmpty);
  });

  test('sign-out still deletes the device token if the write fails', () async {
    final push = start(uid: 'user_1');
    await pumpEventQueue();
    store.fails = true;
    await push.unregister();
    expect(service.deleted, isTrue);
  });

  test('the next user on the same phone gets only their own token', () async {
    final push = start(uid: 'user_1');
    await pumpEventQueue();
    await push.unregister();
    service.token = 'token_2';
    uids
      ..add(null)
      ..add('user_2');
    await pumpEventQueue();
    expect(store.tokens['user_1'], isEmpty);
    expect(store.tokens['user_2'], {'token_2'});
  });

  test('reads the chat id only if it is text', () {
    expect(PushMessage.from(data: {'chatId': 'a_b'}).chatId, 'a_b');
    expect(PushMessage.from(data: {'chatId': ''}).chatId, isNull);
    expect(PushMessage.from(data: {'chatId': 5}).chatId, isNull);
    expect(PushMessage.from().title, 'New message');
  });
}
