using System;
using System.Collections.Generic;
using UnityEngine;

namespace Frontcourt.Unity.MatchViewer
{
    public sealed class CourtProceduralSprites : IDisposable
    {
        private static readonly Color32 HardwoodBase = new Color32(0xB6, 0x83, 0x4D, 0xFF);
        private static readonly Color32 HardwoodStripe = new Color32(0xAE, 0x7C, 0x46, 0xFF);
        private static readonly Color32 HardwoodSeam = new Color32(0x9C, 0x6C, 0x39, 0xFF);
        private static readonly Color32 ArenaBorder = new Color32(0x0B, 0x0E, 0x16, 0xFF);
        private static readonly Color32 CourtWhite = new Color32(0xFF, 0xFF, 0xFF, 0xFF);
        private static readonly Color32 StudioNavy = new Color32(0x10, 0x1B, 0x33, 0xFF);
        private static readonly Color32 RimCrimson = new Color32(0xD6, 0x1F, 0x2C, 0xFF);
        private static readonly Color32 TokenBorder = new Color32(0x09, 0x0B, 0x10, 0xFF);
        private static readonly Color32 BallOrange = new Color32(0xEA, 0x58, 0x0C, 0xFF);
        private static readonly Color32 HaloGold = new Color32(0xFB, 0xBF, 0x24, 0xFF);

        private readonly List<UnityEngine.Object> _ownedObjects = new List<UnityEngine.Object>();

        public Material UnlitSpriteMaterial { get; }
        public Sprite CourtSprite { get; }
        public Sprite TokenSprite { get; }
        public Sprite HaloSprite { get; }
        public Sprite BasketballSprite { get; }
        public Sprite ShadowSprite { get; }

        public CourtProceduralSprites()
        {
            var shader = Shader.Find("Universal Render Pipeline/2D/Sprite-Unlit-Default")
                ?? Shader.Find("Sprites/Default");
            UnlitSpriteMaterial = new Material(shader) { name = "FrontcourtUnlitSpriteMat" };
            _ownedObjects.Add(UnlitSpriteMaterial);

            CourtSprite = CreateCourtSprite();
            TokenSprite = CreateTokenSprite();
            HaloSprite = CreateHaloSprite();
            BasketballSprite = CreateBasketballSprite();
            ShadowSprite = CreateShadowSprite();
        }

        public void Dispose()
        {
            for (var i = 0; i < _ownedObjects.Count; i++)
            {
                var obj = _ownedObjects[i];
                if (obj != null)
                {
                    if (Application.isPlaying)
                    {
                        UnityEngine.Object.Destroy(obj);
                    }
                    else
                    {
                        UnityEngine.Object.DestroyImmediate(obj);
                    }
                }
            }

            _ownedObjects.Clear();
        }

        private Sprite CreateSprite(Texture2D texture, float pixelsPerUnit, string name)
        {
            texture.name = name + "_Tex";
            texture.Apply(updateMipmaps: false, makeNoLongerReadable: true);
            var sprite = Sprite.Create(
                texture,
                new Rect(0f, 0f, texture.width, texture.height),
                new Vector2(0.5f, 0.5f),
                pixelsPerUnit);
            sprite.name = name;
            _ownedObjects.Add(texture);
            _ownedObjects.Add(sprite);
            return sprite;
        }

        private Sprite CreateCourtSprite()
        {
            const int width = 1880;
            const int height = 1000;
            const float ppu = 200f;
            const float halfW = width * 0.5f;
            const float halfH = height * 0.5f;

            var tex = new Texture2D(width, height, TextureFormat.RGBA32, mipChain: false)
            {
                wrapMode = TextureWrapMode.Clamp,
                filterMode = FilterMode.Bilinear
            };
            var pixels = new Color32[width * height];

            // Court geometry in pixel coordinates centered at (0, 0).
            const float borderOuterHalfW = 940f;
            const float borderOuterHalfH = 500f;
            const float lineHalfW = CourtCoordinateMapper.PlayableHalfWidth * ppu;
            const float lineHalfH = CourtCoordinateMapper.PlayableHalfHeight * ppu;
            const float lineThick = 5.0f;
            const float lineHalfT = lineThick * 0.5f;

            const float keyWidth = 380f;
            const float keyHalfH = 160f;
            const float keyInnerEdgeX = lineHalfW - keyWidth; // 532

            const float centerRadius = 120f;
            const float ftRadius = 120f;
            const float arcRadius = 474f;
            const float rimWorldPxX = CourtCoordinateMapper.RimWorldX * ppu; // 802.56
            const float cornerHalfY = 412f;
            var arcStraightEndX = rimWorldPxX - Mathf.Sqrt((arcRadius * arcRadius) - (cornerHalfY * cornerHalfY));

            const float backboardX = 828f;
            const float backboardHalfH = 60f;
            const float rimOuterR = 20f;
            const float rimInnerR = 14f;

            for (var py = 0; py < height; py++)
            {
                var y = py + 0.5f - halfH;
                var absY = Mathf.Abs(y);

                // Alternating hardwood planks matching the broadcast prototype.
                var plankIndex = py / 50;
                var rowInPlank = py % 50;
                Color32 baseWood = (plankIndex & 1) == 0 ? HardwoodBase : HardwoodStripe;
                if (rowInPlank == 0)
                {
                    baseWood = Blend(baseWood, HardwoodSeam, 0.35f);
                }

                for (var px = 0; px < width; px++)
                {
                    var x = px + 0.5f - halfW;
                    var absX = Mathf.Abs(x);
                    var col = baseWood;

                    // Outer dark arena border.
                    if (absX > lineHalfW && absX <= borderOuterHalfW || absY > lineHalfH && absY <= borderOuterHalfH)
                    {
                        col = ArenaBorder;
                    }
                    else
                    {
                        // Painted keys (Royal Navy).
                        if (absX >= keyInnerEdgeX && absX <= lineHalfW && absY <= keyHalfH)
                        {
                            col = StudioNavy;
                        }

                        // Center circle fill (Royal Navy).
                        var centerDist = Mathf.Sqrt((x * x) + (y * y));
                        if (centerDist < centerRadius)
                        {
                            col = Blend(col, StudioNavy, SmoothStep(centerRadius + 0.8f, centerRadius - 0.8f, centerDist));
                        }

                        // Outer boundary white line.
                        var dBoundX = Mathf.Abs(absX - lineHalfW);
                        var dBoundY = Mathf.Abs(absY - lineHalfH);
                        var boundDist = Mathf.Min(dBoundX, dBoundY);
                        col = BlendWhite(col, lineHalfT, boundDist);

                        // Half-court line.
                        col = BlendWhite(col, lineHalfT, absX);

                        // Center circle outline.
                        col = BlendWhite(col, lineHalfT, Mathf.Abs(centerDist - centerRadius));

                        // Key outlines (horizontal top/bottom and vertical inner edge).
                        if (absX >= keyInnerEdgeX - lineHalfT && absX <= lineHalfW + lineHalfT)
                        {
                            col = BlendWhite(col, lineHalfT, Mathf.Abs(absY - keyHalfH));
                        }

                        if (absY <= keyHalfH + lineHalfT)
                        {
                            col = BlendWhite(col, lineHalfT, Mathf.Abs(absX - keyInnerEdgeX));
                        }

                        // Free-throw circles (solid outer half, dashed inner half).
                        var ftDx = absX - keyInnerEdgeX;
                        var ftDist = Mathf.Sqrt((ftDx * ftDx) + (y * y));
                        var ftLineDist = Mathf.Abs(ftDist - ftRadius);
                        if (ftLineDist < lineHalfT + 1.2f)
                        {
                            var isInnerHalf = ftDx > 0f;
                            var draw = true;
                            if (isInnerHalf)
                            {
                                var angle = Mathf.Atan2(y, ftDx);
                                var dashPhase = Mathf.Repeat((angle + Mathf.PI) / (Mathf.PI / 8f), 1f);
                                draw = dashPhase < 0.56f;
                            }

                            if (draw)
                            {
                                col = BlendWhite(col, lineHalfT, ftLineDist);
                            }
                        }

                        // 3-point arc + straight corners (centered on each hoop).
                        if (absX >= arcStraightEndX && absX <= lineHalfW + lineHalfT)
                        {
                            col = BlendWhite(col, lineHalfT, Mathf.Abs(absY - cornerHalfY));
                        }

                        if (absX <= arcStraightEndX + 2f)
                        {
                            var arcDx = rimWorldPxX - absX;
                            var arcDist = Mathf.Sqrt((arcDx * arcDx) + (y * y));
                            // Match corner height smoothly by placing arc center at hoop and clipping at straight corner x.
                            var arcLineDist = Mathf.Abs(arcDist - arcRadius);
                            if (absY <= cornerHalfY + lineHalfT)
                            {
                                col = BlendWhite(col, lineHalfT, arcLineDist);
                            }
                        }

                        // Backboards.
                        if (absY <= backboardHalfH + 1f)
                        {
                            col = BlendWhite(col, 4.0f, Mathf.Abs(absX - backboardX));
                        }

                        // Rims (Crimson ring centered at RimWorldX so ChoreographyBuilder shots land center-rim).
                        var rimDx = absX - rimWorldPxX;
                        var rimDist = Mathf.Sqrt((rimDx * rimDx) + (y * y));
                        if (rimDist <= rimOuterR + 1.2f && rimDist >= rimInnerR - 1.2f)
                        {
                            var rimMid = (rimOuterR + rimInnerR) * 0.5f;
                            var rimHalfT = (rimOuterR - rimInnerR) * 0.5f;
                            var alpha = SmoothStep(rimHalfT + 1.0f, rimHalfT - 0.5f, Mathf.Abs(rimDist - rimMid));
                            col = Blend(col, RimCrimson, alpha);
                        }
                    }

                    pixels[(py * width) + px] = col;
                }
            }

            tex.SetPixels32(pixels);
            return CreateSprite(tex, ppu, "CleanBroadcastCourt");
        }

        private Sprite CreateTokenSprite()
        {
            const int size = 128;
            var tex = new Texture2D(size, size, TextureFormat.RGBA32, mipChain: false)
            {
                wrapMode = TextureWrapMode.Clamp,
                filterMode = FilterMode.Bilinear
            };
            var pixels = new Color32[size * size];
            const float center = size * 0.5f;
            const float outerR = 56f;
            const float borderThick = 6.5f;

            for (var py = 0; py < size; py++)
            {
                for (var px = 0; px < size; px++)
                {
                    var dx = px + 0.5f - center;
                    var dy = py + 0.5f - center;
                    var dist = Mathf.Sqrt((dx * dx) + (dy * dy));
                    var outerAlpha = SmoothStep(outerR + 1.2f, outerR - 1.2f, dist);
                    if (outerAlpha <= 0f)
                    {
                        pixels[(py * size) + px] = new Color32(0, 0, 0, 0);
                        continue;
                    }

                    // Keep fill pure white so SpriteRenderer.color tints jersey color cleanly.
                    var innerFactor = SmoothStep(outerR - borderThick + 1.0f, outerR - borderThick - 1.0f, dist);
                    var col = Blend(TokenBorder, CourtWhite, innerFactor);
                    col.a = (byte)Mathf.RoundToInt(outerAlpha * 255f);
                    pixels[(py * size) + px] = col;
                }
            }

            tex.SetPixels32(pixels);
            return CreateSprite(tex, 128f, "PlayerTokenCircle");
        }

        private Sprite CreateHaloSprite()
        {
            const int size = 128;
            var tex = new Texture2D(size, size, TextureFormat.RGBA32, mipChain: false)
            {
                wrapMode = TextureWrapMode.Clamp,
                filterMode = FilterMode.Bilinear
            };
            var pixels = new Color32[size * size];
            const float center = size * 0.5f;
            const float ringR = 58f;
            const float ringHalfT = 4.5f;

            for (var py = 0; py < size; py++)
            {
                for (var px = 0; px < size; px++)
                {
                    var dx = px + 0.5f - center;
                    var dy = py + 0.5f - center;
                    var dist = Mathf.Sqrt((dx * dx) + (dy * dy));
                    var alpha = SmoothStep(ringHalfT + 1.2f, ringHalfT - 0.8f, Mathf.Abs(dist - ringR));
                    pixels[(py * size) + px] = new Color32(HaloGold.r, HaloGold.g, HaloGold.b, (byte)Mathf.RoundToInt(alpha * 255f));
                }
            }

            tex.SetPixels32(pixels);
            return CreateSprite(tex, 128f, "BallCarrierHalo");
        }

        private Sprite CreateBasketballSprite()
        {
            const int size = 128;
            var tex = new Texture2D(size, size, TextureFormat.RGBA32, mipChain: false)
            {
                wrapMode = TextureWrapMode.Clamp,
                filterMode = FilterMode.Bilinear
            };
            var pixels = new Color32[size * size];
            const float center = size * 0.5f;
            const float outerR = 54f;
            const float borderThick = 8.0f;
            const float seamHalfT = 3.2f;

            for (var py = 0; py < size; py++)
            {
                for (var px = 0; px < size; px++)
                {
                    var dx = px + 0.5f - center;
                    var dy = py + 0.5f - center;
                    var dist = Mathf.Sqrt((dx * dx) + (dy * dy));
                    var outerAlpha = SmoothStep(outerR + 1.2f, outerR - 1.2f, dist);
                    if (outerAlpha <= 0f)
                    {
                        pixels[(py * size) + px] = new Color32(0, 0, 0, 0);
                        continue;
                    }

                    var innerFactor = SmoothStep(outerR - borderThick + 1.0f, outerR - borderThick - 1.0f, dist);
                    var col = Blend(TokenBorder, BallOrange, innerFactor);
                    var seamDist = Mathf.Min(Mathf.Abs(dx), Mathf.Abs(dy));
                    var seamAlpha = SmoothStep(seamHalfT + 0.8f, seamHalfT - 0.8f, seamDist);
                    col = Blend(col, TokenBorder, seamAlpha * 0.9f);
                    col.a = (byte)Mathf.RoundToInt(outerAlpha * 255f);
                    pixels[(py * size) + px] = col;
                }
            }

            tex.SetPixels32(pixels);
            return CreateSprite(tex, 128f, "BasketballSprite");
        }

        private Sprite CreateShadowSprite()
        {
            const int size = 64;
            var tex = new Texture2D(size, size, TextureFormat.RGBA32, mipChain: false)
            {
                wrapMode = TextureWrapMode.Clamp,
                filterMode = FilterMode.Bilinear
            };
            var pixels = new Color32[size * size];
            const float center = size * 0.5f;
            const float maxR = 28f;

            for (var py = 0; py < size; py++)
            {
                for (var px = 0; px < size; px++)
                {
                    var dx = px + 0.5f - center;
                    var dy = py + 0.5f - center;
                    var dist = Mathf.Sqrt((dx * dx) + (dy * dy));
                    var alpha = SmoothStep(maxR, 0f, dist) * 0.42f;
                    pixels[(py * size) + px] = new Color32(0x05, 0x07, 0x0B, (byte)Mathf.RoundToInt(alpha * 255f));
                }
            }

            tex.SetPixels32(pixels);
            return CreateSprite(tex, 64f, "GroundShadow");
        }

        private static Color32 BlendWhite(Color32 bg, float halfThickness, float distance)
        {
            var alpha = SmoothStep(halfThickness + 1.0f, halfThickness - 0.6f, distance);
            return alpha <= 0f ? bg : Blend(bg, CourtWhite, alpha);
        }

        private static Color32 Blend(Color32 a, Color32 b, float t)
        {
            t = Mathf.Clamp01(t);
            return new Color32(
                (byte)Mathf.RoundToInt(a.r + ((b.r - a.r) * t)),
                (byte)Mathf.RoundToInt(a.g + ((b.g - a.g) * t)),
                (byte)Mathf.RoundToInt(a.b + ((b.b - a.b) * t)),
                255);
        }

        private static float SmoothStep(float edge0, float edge1, float x)
        {
            var t = Mathf.Clamp01((x - edge0) / (edge1 - edge0));
            return t * t * (3f - (2f * t));
        }
    }
}
