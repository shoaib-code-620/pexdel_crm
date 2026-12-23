import 'package:flutter_test/flutter_test.dart';
import 'package:sis_attendance/tasks_screen.dart';

void main() {
  test('cards are read out of the website board', () {
    final c = cardsFrom('<section data-status="doing"><article class="tk-card " data-id="7" data-status="doing"> <div class="tk-top"> <span class="tk-project">App</span> </div> <h3>Fix &amp; ship</h3> '
        '<div class="tk-meta"> <span><i class="far fa-comment"></i> 2</span> </div> <div class="tk-foot"><span class="tk-faces"><span class="tk-face is-yes" title="Sam"></span></span></div></article></section>');
    expect(c.single.id, 7);
    expect(c.single.status, 'doing');
    expect(c.single.title, 'Fix & ship');
    expect(c.single.project, 'App');
    expect(c.single.meta, '💬 2');
    expect(c.single.people, 'Sam');
    expect(cardsFrom(''), isEmpty);
  });

  test('buttons follow where the task stands', () {
    expect(taskMoves('review', false).keys, ['approve', 'changes']);
    expect(taskMoves('doing', true).keys, ['unblock']);
    expect(taskMoves('done', false), isEmpty);
  });
}
