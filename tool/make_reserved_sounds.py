"""assets/alarms 의 알람음을 이어 붙여 OS 예약 알람용 10초짜리 소리를 만든다.

실행: python tool/make_reserved_sounds.py

예약 알람은 앱이 꺼진 뒤 OS 가 직접 울리므로 Flutter assets 를 쓸 수 없다.
그래서 안드로이드(res/raw)와 아이폰(Runner/Sounds)에 파일로 넣어 둔다.
"""
import os
import wave

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
SOURCE = os.path.join(ROOT, 'assets', 'alarms')
TARGETS = [
    os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res', 'raw'),
    os.path.join(ROOT, 'ios', 'Runner', 'Sounds'),
]
SECONDS = 10

for file in sorted(os.listdir(SOURCE)):
    with wave.open(os.path.join(SOURCE, file)) as f:
        params, data = f.getparams(), f.readframes(f.getnframes())
    times = max(1, round(SECONDS * params.framerate / params.nframes))
    for target in TARGETS:
        os.makedirs(target, exist_ok=True)
        with wave.open(os.path.join(target, 'alarm_' + file), 'wb') as f:
            f.setparams(params)
            f.writeframes(data * times)
    print(f'alarm_{file}: {times * params.nframes / params.framerate:.1f}초')
