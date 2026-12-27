using Frontcourt.Core.Choreography;
using UnityEngine;

namespace Frontcourt.Unity.MatchViewer
{
    public static class CourtCoordinateMapper
    {
        public const float CourtWidth = 9.4f;
        public const float CourtHeight = 5.0f;
        public const float PlayableHalfWidth = 4.56f;
        public const float PlayableHalfHeight = 2.36f;
        public const float FitWidth = 9.80f;
        public const float FitHeight = 5.36f;
        public const float RimWorldX = 4.0128f;
        public static readonly Rect DefaultCameraRect = new Rect(0.01f, 0.14f, 0.64f, 0.72f);

        public static Vector3 ToWorldPosition(CourtPoint point, float z = 0f)
        {
            var x = Mathf.Lerp(-PlayableHalfWidth, PlayableHalfWidth, (float)point.X);
            var y = Mathf.Lerp(PlayableHalfHeight, -PlayableHalfHeight, (float)point.Y);
            return new Vector3(x, y, z);
        }

        public static Rect ComputeCameraRect(Rect viewportWorldBound, Rect panelWorldBound)
        {
            if (panelWorldBound.width <= 0.01f || panelWorldBound.height <= 0.01f ||
                viewportWorldBound.width <= 0.01f || viewportWorldBound.height <= 0.01f)
            {
                return DefaultCameraRect;
            }

            var x = Mathf.Clamp01((viewportWorldBound.xMin - panelWorldBound.xMin) / panelWorldBound.width);
            var width = Mathf.Clamp01(viewportWorldBound.width / panelWorldBound.width);
            var height = Mathf.Clamp01(viewportWorldBound.height / panelWorldBound.height);
            var y = Mathf.Clamp01(1f - ((viewportWorldBound.yMax - panelWorldBound.yMin) / panelWorldBound.height));

            width = Mathf.Min(width, 1f - x);
            height = Mathf.Min(height, 1f - y);

            if (width <= 0.001f || height <= 0.001f)
            {
                return DefaultCameraRect;
            }

            return new Rect(x, y, width, height);
        }

        public static float ComputeOrthographicSize(Rect cameraRect, int screenWidth, int screenHeight)
        {
            var pixelWidth = Mathf.Max(1f, cameraRect.width * Mathf.Max(1, screenWidth));
            var pixelHeight = Mathf.Max(1f, cameraRect.height * Mathf.Max(1, screenHeight));
            var aspect = pixelWidth / pixelHeight;

            var sizeForHeight = FitHeight * 0.5f;
            var sizeForWidth = (FitWidth * 0.5f) / aspect;
            return Mathf.Max(sizeForHeight, sizeForWidth);
        }
    }
}
