using Frontcourt.Unity.MatchViewer;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering.Universal;
using UnityEngine.UIElements;

namespace Frontcourt.Unity.Editor
{
    public static class LiveMatchSceneBuilder
    {
        private const string PanelSettingsPath = "Assets/UI/LiveMatchPanelSettings.asset";
        private const string UxmlPath = "Assets/UI/LiveMatch.uxml";
        private const string ScenePath = "Assets/Scenes/LiveMatchScene.unity";
        private const string SmokeScenePath = "Assets/Scenes/SmokeScene.unity";

        [MenuItem("Frontcourt/Setup Live Match Scene")]
        public static void BuildLiveMatchScene()
        {
            var panelSettings = GetOrCreatePanelSettings();
            var uxml = AssetDatabase.LoadAssetAtPath<VisualTreeAsset>(UxmlPath);
            if (uxml == null)
            {
                throw new System.InvalidOperationException($"Could not load VisualTreeAsset at '{UxmlPath}'.");
            }

            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

            // Backdrop camera fills full frame with obsidian (#080A0F) behind the transparent UI root.
            var backdropGo = new GameObject("BackdropCamera");
            backdropGo.transform.position = new Vector3(0f, 0f, -20f);
            var backdropCam = backdropGo.AddComponent<Camera>();
            backdropCam.orthographic = true;
            backdropCam.orthographicSize = 5f;
            backdropCam.depth = -1f;
            backdropCam.clearFlags = CameraClearFlags.SolidColor;
            backdropCam.backgroundColor = new Color32(0x08, 0x0A, 0x0F, 0xFF);
            backdropCam.cullingMask = 0;
            backdropCam.allowHDR = false;
            backdropCam.allowMSAA = false;
            var backdropUrp = backdropGo.AddComponent<UniversalAdditionalCameraData>();
            backdropUrp.renderType = CameraRenderType.Base;

            // Dedicated 2D URP Camera viewport rendering the Clean Broadcast court.
            var courtCamGo = new GameObject("CourtCamera");
            courtCamGo.tag = "MainCamera";
            courtCamGo.transform.position = new Vector3(0f, 0f, -10f);
            var courtCam = courtCamGo.AddComponent<Camera>();
            courtCam.orthographic = true;
            courtCam.depth = 0f;
            courtCam.clearFlags = CameraClearFlags.SolidColor;
            courtCam.backgroundColor = new Color32(0x09, 0x0C, 0x12, 0xFF);
            courtCam.rect = CourtCoordinateMapper.DefaultCameraRect;
            courtCam.orthographicSize = CourtCoordinateMapper.ComputeOrthographicSize(courtCam.rect, 1440, 900);
            courtCam.allowHDR = false;
            courtCam.allowMSAA = true;
            var courtUrp = courtCamGo.AddComponent<UniversalAdditionalCameraData>();
            courtUrp.renderType = CameraRenderType.Base;

            // Procedural Clean Broadcast court + 10 tokens + basketball.
            var courtRootGo = new GameObject("CourtRoot");
            var courtRenderer = courtRootGo.AddComponent<CourtRenderer2D>();

            // UI Toolkit shell (ESPN Studio Desk / Variant A).
            var uiGo = new GameObject("LiveMatchUI");
            var uiDoc = uiGo.AddComponent<UIDocument>();
            uiDoc.panelSettings = panelSettings;
            uiDoc.visualTreeAsset = uxml;
            uiDoc.sortingOrder = 10f;
            var hudController = uiGo.AddComponent<LiveMatchHudController>();
            hudController.SetCourtCamera(courtCam);

            // Thin adapter controller coordinating MatchSimulator -> ChoreographyBuilder -> Court + HUD.
            var controllerGo = new GameObject("LiveMatchController");
            var controller = controllerGo.AddComponent<LiveMatchController>();
            controller.ConfigureReferences(courtRenderer, hudController, courtCam);

            EditorUtility.SetDirty(uiDoc);
            EditorUtility.SetDirty(hudController);
            EditorUtility.SetDirty(controller);

            AssetDatabase.SaveAssets();

            if (!EditorSceneManager.SaveScene(scene, ScenePath))
            {
                throw new System.InvalidOperationException($"Failed to save scene '{ScenePath}'.");
            }

            EditorBuildSettings.scenes = new[]
            {
                new EditorBuildSettingsScene(ScenePath, enabled: true),
                new EditorBuildSettingsScene(SmokeScenePath, enabled: true)
            };

            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();
            Debug.Log($"[Frontcourt] LiveMatchScene generated and saved to '{ScenePath}'.");
        }

        private static PanelSettings GetOrCreatePanelSettings()
        {
            var existing = AssetDatabase.LoadAssetAtPath<PanelSettings>(PanelSettingsPath);
            if (existing != null)
            {
                ConfigurePanelSettings(existing);
                EditorUtility.SetDirty(existing);
                return existing;
            }

            var created = ScriptableObject.CreateInstance<PanelSettings>();
            ConfigurePanelSettings(created);
            AssetDatabase.CreateAsset(created, PanelSettingsPath);
            AssetDatabase.SaveAssets();
            AssetDatabase.ImportAsset(PanelSettingsPath);
            var loaded = AssetDatabase.LoadAssetAtPath<PanelSettings>(PanelSettingsPath);
            if (loaded == null)
            {
                throw new System.InvalidOperationException($"Could not load created PanelSettings at '{PanelSettingsPath}'.");
            }

            return loaded;
        }

        private static void ConfigurePanelSettings(PanelSettings settings)
        {
            settings.scaleMode = PanelScaleMode.ScaleWithScreenSize;
            settings.referenceResolution = new Vector2Int(1440, 900);
            settings.screenMatchMode = PanelScreenMatchMode.MatchWidthOrHeight;
            settings.match = 0.5f;
            settings.clearColor = false;
            settings.colorClearValue = Color.clear;
        }
    }
}
