using Frontcourt.Core.Choreography;
using UnityEngine;

namespace Frontcourt.Unity.MatchViewer
{
    public sealed class CourtRenderer2D : MonoBehaviour
    {
        private const int TokenCount = 10;
        private const float BaseBallScale = 0.22f;

        private CourtProceduralSprites? _sprites;
        private PlayerTokenView[]? _tokens;
        private Transform? _ballTransform;
        private Transform? _ballShadowTransform;
        private TextMesh? _centerCrest;
        private bool _initialized;

        public void Initialize(string homeAbbreviation)
        {
            if (_initialized)
            {
                if (_centerCrest != null)
                {
                    _centerCrest.text = homeAbbreviation.ToUpperInvariant();
                }

                return;
            }

            _sprites = new CourtProceduralSprites();
            var font = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");

            var courtGo = new GameObject("HardwoodCourt");
            courtGo.transform.SetParent(transform, worldPositionStays: false);
            courtGo.transform.localPosition = new Vector3(0f, 0f, 0.5f);
            var courtRenderer = courtGo.AddComponent<SpriteRenderer>();
            courtRenderer.sprite = _sprites.CourtSprite;
            courtRenderer.sharedMaterial = _sprites.UnlitSpriteMaterial;
            courtRenderer.sortingOrder = 0;

            var crestGo = new GameObject("CenterCrest");
            crestGo.transform.SetParent(transform, worldPositionStays: false);
            crestGo.transform.localPosition = new Vector3(0f, 0f, 0.4f);
            _centerCrest = crestGo.AddComponent<TextMesh>();
            _centerCrest.font = font;
            _centerCrest.fontSize = 96;
            _centerCrest.characterSize = 0.042f;
            _centerCrest.fontStyle = FontStyle.Bold;
            _centerCrest.anchor = TextAnchor.MiddleCenter;
            _centerCrest.alignment = TextAlignment.Center;
            _centerCrest.color = new Color(1f, 1f, 1f, 0.88f);
            _centerCrest.text = homeAbbreviation.ToUpperInvariant();
            var crestRenderer = crestGo.GetComponent<MeshRenderer>();
            if (crestRenderer != null)
            {
                if (font.material != null)
                {
                    crestRenderer.sharedMaterial = font.material;
                }

                crestRenderer.sortingOrder = 2;
            }

            _tokens = new PlayerTokenView[TokenCount];
            for (var i = 0; i < TokenCount; i++)
            {
                _tokens[i] = new PlayerTokenView($"PlayerToken_{i:D2}", transform, _sprites, font);
            }

            var ballShadowGo = new GameObject("BasketballShadow");
            ballShadowGo.transform.SetParent(transform, worldPositionStays: false);
            ballShadowGo.transform.localScale = new Vector3(0.28f, 0.28f, 1f);
            var ballShadowRenderer = ballShadowGo.AddComponent<SpriteRenderer>();
            ballShadowRenderer.sprite = _sprites.ShadowSprite;
            ballShadowRenderer.sharedMaterial = _sprites.UnlitSpriteMaterial;
            ballShadowRenderer.sortingOrder = 18;
            _ballShadowTransform = ballShadowGo.transform;

            var ballGo = new GameObject("Basketball");
            ballGo.transform.SetParent(transform, worldPositionStays: false);
            ballGo.transform.localScale = new Vector3(BaseBallScale, BaseBallScale, 1f);
            var ballRenderer = ballGo.AddComponent<SpriteRenderer>();
            ballRenderer.sprite = _sprites.BasketballSprite;
            ballRenderer.sharedMaterial = _sprites.UnlitSpriteMaterial;
            ballRenderer.sortingOrder = 20;
            _ballTransform = ballGo.transform;

            _initialized = true;
        }

        public void RenderFrame(LiveMatchFrame frame)
        {
            if (!_initialized || _tokens == null || _ballTransform == null || _ballShadowTransform == null)
            {
                return;
            }

            var count = Mathf.Min(_tokens.Length, frame.Players.Count);
            for (var i = 0; i < count; i++)
            {
                var player = frame.Players[i];
                var worldPos = CourtCoordinateMapper.ToWorldPosition(player.Position, -0.1f);
                _tokens[i].Apply(player, worldPos);
            }

            var ballGround = CourtCoordinateMapper.ToWorldPosition(frame.BallPosition, -0.2f);
            var arc = (float)frame.BallArcHeight;

            _ballShadowTransform.localPosition = new Vector3(ballGround.x, ballGround.y - 0.04f, -0.18f);
            var shadowScale = Mathf.Lerp(0.28f, 0.16f, arc);
            _ballShadowTransform.localScale = new Vector3(shadowScale, shadowScale, 1f);

            _ballTransform.localPosition = new Vector3(ballGround.x, ballGround.y + (arc * 0.24f), -0.25f);
            var ballScale = BaseBallScale * (1f + (arc * 0.35f));
            _ballTransform.localScale = new Vector3(ballScale, ballScale, 1f);
        }

        private void OnDestroy()
        {
            _sprites?.Dispose();
            _sprites = null;
            _initialized = false;
        }
    }
}
