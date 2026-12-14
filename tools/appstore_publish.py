"""App Store 버전 출시 — GitHub Actions 「appstore-publish」에서 손으로 실행.

「개발자 출시 대기 중」(PENDING_DEVELOPER_RELEASE)인 버전 하나를 출시한다
(App Store Connect의 「이 버전 출시」 버튼과 같음). 다른 상태면 아무것도 하지 않고 멈춘다.
키는 환경 변수(APPSTORE_KEY_ID · APPSTORE_ISSUER_ID · APPSTORE_KEY_P8)로만 받는다.
"""
import sys

from appstore_metadata import BUNDLE, call


def main(version):
    aid = call('GET', '/apps', params={'filter[bundleId]': BUNDLE})['data'][0]['id']
    vs = call('GET', f'/apps/{aid}/appStoreVersions',
              params={'filter[platform]': 'IOS', 'filter[versionString]': version})['data']
    if not vs:
        sys.exit(f'버전 {version}을 찾지 못했어요')
    v = vs[0]
    state = v['attributes'].get('appStoreState')
    print('버전', version, state)
    if state != 'PENDING_DEVELOPER_RELEASE':
        sys.exit(f'「개발자 출시 대기 중」이 아니라서 멈춰요 ({state})')
    call('POST', '/appStoreVersionReleaseRequests', {'data': {
        'type': 'appStoreVersionReleaseRequests',
        'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': v['id']}}}}})
    after = call('GET', f"/appStoreVersions/{v['id']}")['data']['attributes'].get('appStoreState')
    print('출시 요청 보냄 →', after)


if __name__ == '__main__':
    main(sys.argv[1])
