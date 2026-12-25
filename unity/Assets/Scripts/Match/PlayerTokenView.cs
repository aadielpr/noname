using Frontcourt.Core.Choreography;
using Frontcourt.Core.Domain;
using UnityEngine;

namespace Frontcourt.Unity.MatchViewer
{
    public sealed class PlayerTokenView
    {
        private static readonly Color HomeCrimson = new Color32(0xD6, 0x1F, 0x2C, 0xFF);
        private static readonly Color AwayRoyal = new Color32(0x25, 0x63, 0xEB, 0xFF);

        private readonly Transform _root;
        private readonly SpriteRenderer _jerseyRenderer;
        private readonly SpriteRenderer _haloRenderer;
        private readonly TextMesh _numberMesh;
        private int _cachedJerseyNumber = -1;
        private FranchiseSide _cachedSide;
        private bool _hasSide;

        public GameObject GameObject => _root.gameObject;

        public PlayerTokenView(string name, Transform parent, CourtProceduralSprites sprites, Font font)
        {
            var go = new GameObject(name);
            _root = go.transform;
            _root.SetParent(parent, worldPositionStays: false);

            var shadowGo = new GameObject("Shadow");
            shadowGo.transform.SetParent(_root, worldPositionStays: false);
            shadowGo.transform.localPosition = new Vector3(0f, -0.04f, 0.02f);
            shadowGo.transform.localScale = new Vector3(0.56f, 0.56f, 1f);
            var shadowRenderer = shadowGo.AddComponent<SpriteRenderer>();
            shadowRenderer.sprite = sprites.ShadowSprite;
            shadowRenderer.sharedMaterial = sprites.UnlitSpriteMaterial;
            shadowRenderer.sortingOrder = 5;

            var haloGo = new GameObject("CarrierHalo");
            haloGo.transform.SetParent(_root, worldPositionStays: false);
            haloGo.transform.localPosition = new Vector3(0f, 0f, 0.01f);
            haloGo.transform.localScale = new Vector3(0.62f, 0.62f, 1f);
            _haloRenderer = haloGo.AddComponent<SpriteRenderer>();
            _haloRenderer.sprite = sprites.HaloSprite;
            _haloRenderer.sharedMaterial = sprites.UnlitSpriteMaterial;
            _haloRenderer.sortingOrder = 8;
            _haloRenderer.enabled = false;

            var jerseyGo = new GameObject("Jersey");
            jerseyGo.transform.SetParent(_root, worldPositionStays: false);
            jerseyGo.transform.localScale = new Vector3(0.50f, 0.50f, 1f);
            _jerseyRenderer = jerseyGo.AddComponent<SpriteRenderer>();
            _jerseyRenderer.sprite = sprites.TokenSprite;
            _jerseyRenderer.sharedMaterial = sprites.UnlitSpriteMaterial;
            _jerseyRenderer.sortingOrder = 10;

            var labelGo = new GameObject("Number");
            labelGo.transform.SetParent(_root, worldPositionStays: false);
            labelGo.transform.localPosition = new Vector3(0f, 0f, -0.05f);
            _numberMesh = labelGo.AddComponent<TextMesh>();
            _numberMesh.font = font;
            _numberMesh.fontSize = 72;
            _numberMesh.characterSize = 0.030f;
            _numberMesh.fontStyle = FontStyle.Bold;
            _numberMesh.anchor = TextAnchor.MiddleCenter;
            _numberMesh.alignment = TextAlignment.Center;
            _numberMesh.color = Color.white;

            var meshRenderer = labelGo.GetComponent<MeshRenderer>();
            if (meshRenderer != null)
            {
                if (font.material != null)
                {
                    meshRenderer.sharedMaterial = font.material;
                }

                meshRenderer.sortingOrder = 15;
            }
        }

        public void Apply(LivePlayerFrame frame, Vector3 worldPosition)
        {
            _root.localPosition = worldPosition;

            if (!_hasSide || _cachedSide != frame.Side)
            {
                _cachedSide = frame.Side;
                _hasSide = true;
                _jerseyRenderer.color = frame.Side == FranchiseSide.Home ? HomeCrimson : AwayRoyal;
            }

            if (_cachedJerseyNumber != frame.JerseyNumber)
            {
                _cachedJerseyNumber = frame.JerseyNumber;
                _numberMesh.text = frame.JerseyNumber.ToString();
            }

            _haloRenderer.enabled = frame.HasBall;
        }
    }
}
