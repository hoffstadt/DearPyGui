#include "mvViewport.h"

#include "mvAppleSpecifics.h"
#include "mvCallbackRegistry.h"

#include "mvFontManager.h"
#include "mvToolManager.h"

#include <implot.h>
#include "imnodes.h"
#include "imgui.h"
#include "imgui_impl_glfw.h"
#include "imgui_impl_metal.h"
#include <stdio.h>

 mvViewport*
mvCreateViewport()
{
    auto viewport = new mvViewport();
    viewport->platformSpecifics = new mvViewportData();
    return viewport;
}

static void
window_close_callback(GLFWwindow* window)
{
    if (GContext->viewport->disableClose) {
        mvAddOwnerlessCallback(GContext->callbackRegistry->onCloseCallback, GContext->callbackRegistry->onCloseCallbackUserData);
    }
    else {
        StopRendering();
    }
}

static void
window_size_callback(GLFWwindow* window, int width, int height)
{
    GContext->viewport->actualHeight = height;
    GContext->viewport->clientHeight = height;
    GContext->viewport->actualWidth = width;
    GContext->viewport->clientWidth = width;
    GContext->viewport->resized = true;
}

static void
glfw_error_callback(int error, const char *description)
{
    fprintf(stderr, "Glfw Error %d: %s\n", error, description);
}

 void
mvCleanupViewport(mvViewport& viewport)
{
    auto viewportData = (mvViewportData*)viewport.platformSpecifics;

    // Cleanup
    ImGui_ImplMetal_Shutdown();
    ImGui_ImplGlfw_Shutdown();

    glfwDestroyWindow(viewportData->handle);
    glfwTerminate();

    delete viewportData;
    viewport.platformSpecifics = nullptr;
}

 void
mvShowViewport(mvViewport& viewport, bool minimized, bool maximized)
{
    auto viewportData = (mvViewportData*)viewport.platformSpecifics;

    // Setup window
    glfwSetErrorCallback(glfw_error_callback);
    glfwInitHint(GLFW_COCOA_CHDIR_RESOURCES, GLFW_FALSE);
    glfwInit();

    if (!viewport.resizable)
        glfwWindowHint(GLFW_RESIZABLE, GLFW_FALSE);
    if(viewport.alwaysOnTop)
        glfwWindowHint(GLFW_FLOATING, GLFW_TRUE);
    if(maximized)
        glfwWindowHint(GLFW_MAXIMIZED, GLFW_TRUE);
    else if(minimized)
        glfwWindowHint(GLFW_AUTO_ICONIFY, GLFW_TRUE);
    if(!viewport.decorated)
        glfwWindowHint(GLFW_DECORATED, GLFW_FALSE);
    glfwWindowHint(GLFW_COCOA_GRAPHICS_SWITCHING, GLFW_FALSE);

    // Create window with graphics context
    glfwWindowHint(GLFW_CLIENT_API, GLFW_NO_API);
    glfwWindowHint(GLFW_COCOA_RETINA_FRAMEBUFFER, GLFW_FALSE);
    viewportData->handle = glfwCreateWindow((int)viewport.actualWidth, (int)viewport.actualHeight, viewport.title.c_str(), nullptr, nullptr);
    glfwSetWindowPos(viewportData->handle, viewport.xpos, viewport.ypos);
    glfwSetWindowSizeLimits(viewportData->handle, (int)viewport.minwidth, (int)viewport.minheight, (int)viewport.maxwidth, (int)viewport.maxheight);

    GContext->viewport->clientHeight = viewport.actualHeight;
    GContext->viewport->clientWidth = viewport.actualWidth;

    ImGuiIO &io = ImGui::GetIO();
    io.ConfigWindowsMoveFromTitleBarOnly = true;

	if (GContext->IO.loadIniFile)
	{
		ImGui::LoadIniSettingsFromDisk(GContext->IO.iniFile.c_str());
		io.IniFilename = nullptr;
		if(GContext->IO.autoSaveIniFile)
			io.IniFilename = GContext->IO.iniFile.c_str();
	}
	else
	{
		if (GContext->IO.iniFile.empty())
			io.IniFilename = nullptr;
		else
			io.IniFilename = GContext->IO.iniFile.c_str();
	}

    (void) io;

    if(GContext->IO.kbdNavigation)
        io.ConfigFlags |= ImGuiConfigFlags_NavEnableKeyboard;  // Enable Keyboard Controls

    //io.ConfigFlags |= ImGuiConfigFlags_NavEnableGamepad;   // Enable Gamepad Controls
    
    if(GContext->IO.docking)
        io.ConfigFlags |= ImGuiConfigFlags_DockingEnable;

    io.ConfigDockingWithShift = GContext->IO.dockingShiftOnly;

    // Setup style
    ImGui::StyleColorsDark();
    SetDefaultTheme();

    ImGui_ImplGlfw_InitForOpenGL(viewportData->handle, true);

    // Setup callbacks
    glfwSetWindowSizeCallback(viewportData->handle, window_size_callback);
    //glfwSetFramebufferSizeCallback(m_window, window_size_callback);
    glfwSetWindowCloseCallback(viewportData->handle, window_close_callback);
}
  
 void
mvMaximizeViewport(mvViewport& viewport)
{
    auto viewportData = (mvViewportData*)viewport.platformSpecifics;
    glfwMaximizeWindow(viewportData->handle);
}

 void
mvMinimizeViewport(mvViewport& viewport)
{
    auto viewportData = (mvViewportData*)viewport.platformSpecifics;
    glfwIconifyWindow(viewportData->handle);
}

 void
mvRestoreViewport(mvViewport& viewport)
{
    auto viewportData = (mvViewportData*)viewport.platformSpecifics;
    glfwRestoreWindow(viewportData->handle);
}

 void
mvRenderFrame()
{
    mvViewport* viewport = GContext->viewport;
    auto viewportData = (mvViewportData*)viewport->platformSpecifics;

    mvGraphics& graphics = GContext->graphics;
    auto graphicsData = (mvGraphics_Metal*)graphics.backendSpecifics;

    viewport->running = !glfwWindowShouldClose(viewportData->handle);

    if(viewport->posDirty)
    {
        glfwSetWindowPos(viewportData->handle, viewport->xpos, viewport->ypos);
        viewport->posDirty = false;
    }

    if(viewport->sizeDirty)
    {
        glfwSetWindowSizeLimits(viewportData->handle, (int)viewport->minwidth, (int)viewport->minheight, (int)viewport->maxwidth, (int)viewport->maxheight);
        glfwSetWindowSize(viewportData->handle, viewport->actualWidth, viewport->actualHeight);
        viewport->sizeDirty = false;
    }

    if(viewport->modesDirty)
    {
        glfwSetWindowAttrib(viewportData->handle, GLFW_RESIZABLE, viewport->resizable ? GLFW_TRUE : GLFW_FALSE);
        glfwSetWindowAttrib(viewportData->handle, GLFW_DECORATED, viewport->decorated ? GLFW_TRUE : GLFW_FALSE);
        glfwSetWindowAttrib(viewportData->handle, GLFW_FLOATING, viewport->alwaysOnTop ? GLFW_TRUE : GLFW_FALSE);
        viewport->modesDirty = false;
    }

    if (viewport->titleDirty)
    {
        glfwSetWindowTitle(viewportData->handle, viewport->title.c_str());
        viewport->titleDirty = false;
    }

    if(glfwGetWindowAttrib(viewportData->handle, GLFW_ICONIFIED))
    {
        glfwWaitEvents();
        return;
    }

    @autoreleasepool {

        // Poll and handle events (inputs, window resize, etc.)
        // You can read the io.WantCaptureMouse, io.WantCaptureKeyboard flags to tell if dear imgui wants to use your inputs.
        // - When io.WantCaptureMouse is true, do not dispatch mouse input data to your main application.
        // - When io.WantCaptureKeyboard is true, do not dispatch keyboard input data to your main application.
        // Generally you may always pass all inputs to dear imgui, and hide them from your application based on those two flags.
        if (GContext->IO.waitForInput)
            glfwWaitEvents();
        else
            glfwPollEvents();

        {
		    // Font manager is thread-unsafe, so we'd better sync it
            std::lock_guard lk(GContext->mutex);
            mvToolManager::GetFontManager().updateAtlas();
        }

        NSWindow *nswin = glfwGetCocoaWindow(viewportData->handle);
        if(nswin.isVisible && (nswin.occlusionState & NSWindowOcclusionStateVisible) == 0)
            usleep(32000u);

        viewportData->layer.displaySyncEnabled = viewport->vsync;

        int width;
        int height;
        glfwGetFramebufferSize(viewportData->handle, &width, &height);
        viewportData->layer.drawableSize = CGSizeMake(width, height);
        id <CAMetalDrawable> drawable = [viewportData->layer nextDrawable];

        id <MTLCommandBuffer> commandBuffer = [graphicsData->commandQueue commandBuffer];
        graphicsData->renderPassDescriptor.colorAttachments[0].clearColor = MTLClearColorMake(viewport->clearColor.r,
                                                                                    viewport->clearColor.g,
                                                                                    viewport->clearColor.b,
                                                                                    viewport->clearColor.a);
        graphicsData->renderPassDescriptor.colorAttachments[0].texture = drawable.texture;
        graphicsData->renderPassDescriptor.colorAttachments[0].loadAction = MTLLoadActionClear;
        graphicsData->renderPassDescriptor.colorAttachments[0].storeAction = MTLStoreActionStore;
        id <MTLRenderCommandEncoder> renderEncoder = [commandBuffer renderCommandEncoderWithDescriptor:graphicsData->renderPassDescriptor];
        [renderEncoder pushDebugGroup:@"ImGui demo"];


        {
		    // Locking the mutex while we're touching thread-sensitive data
            std::lock_guard lk(GContext->mutex);

            // Start the Dear ImGui frame
            ImGui_ImplMetal_NewFrame(graphicsData->renderPassDescriptor);
            ImGui_ImplGlfw_NewFrame();

            // Note: ImGui::NewFrame can conflict with get_text_size() on fonts:
            // in particular, it can do SetCurrentFont() somewhere in the middle of
            // get_text_size(), and thus ruin its measurements.
            // That's why we cover NewFrame() with the mutex, too.
            ImGui::NewFrame();

            Render();

            glfwGetWindowPos(viewportData->handle, &viewport->xpos, &viewport->ypos);
        }

        // Rendering
        ImGui::Render();
        ImGui_ImplMetal_RenderDrawData(ImGui::GetDrawData(), commandBuffer, renderEncoder);

        [renderEncoder popDebugGroup];
        [renderEncoder endEncoding];

        // Stage 1: Schedule blit if frame tasks are pending
        if (!GContext->callbackRegistry->frameBufTasks.empty())
        {
            // Lazy-create or resize staging texture
            id<MTLTexture> drawTex = drawable.texture;
            NSUInteger texW = drawTex.width;
            NSUInteger texH = drawTex.height;
            if (graphicsData->stagingTexture == nil ||
                graphicsData->stagingTexture.width != texW ||
                graphicsData->stagingTexture.height != texH)
            {
                MTLTextureDescriptor* stagingDesc = 
                        [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:texW height:texH mipmapped:NO];
                stagingDesc.storageMode = MTLStorageModeManaged;
                stagingDesc.usage = MTLTextureUsageShaderRead;
                graphicsData->stagingTexture = [graphicsData->device newTextureWithDescriptor:stagingDesc];
            }

            id<MTLBlitCommandEncoder> blitEncoder = [commandBuffer blitCommandEncoder];
            [blitEncoder copyFromTexture:drawTex
                             sourceSlice:0
                             sourceLevel:0
                            sourceOrigin:MTLOriginMake(0, 0, 0)
                              sourceSize:MTLSizeMake(texW, texH, 1)
                               toTexture:graphicsData->stagingTexture
                        destinationSlice:0
                        destinationLevel:0
                       destinationOrigin:MTLOriginMake(0, 0, 0)];
            [blitEncoder synchronizeResource:graphicsData->stagingTexture];
            [blitEncoder endEncoding];
            graphicsData->frameCapture = true;
        }

        [commandBuffer presentDrawable:drawable];
        [commandBuffer commit];

        // Stage 2: Read back pixels and drain frame tasks
        if (graphicsData->frameCapture)
        {
            graphicsData->frameCapture = false;

            [commandBuffer waitUntilCompleted];
            NSUInteger texW = graphicsData->stagingTexture.width;
            NSUInteger texH = graphicsData->stagingTexture.height;
            NSUInteger rowBytes = texW * 4;
            std::vector<uint8_t> buf(rowBytes * texH);
            [graphicsData->stagingTexture getBytes:&buf[0]
                                       bytesPerRow:rowBytes
                                        fromRegion:MTLRegionMake2D(0, 0, texW, texH)
                                       mipmapLevel:0];
            // BGRA -> RGBA swap
            uint8_t* red = &buf[0];
            uint8_t* blue = &buf[2];
            for (NSUInteger i = 0; i < texW * texH; ++i, red += 4, blue += 4)
                std::swap(*red, *blue);

            mvFrameBitmap bmp;
            bmp.data = &buf[0];
            bmp.width = (int)texW;
            bmp.height = (int)texH;
            bmp.stride = (int)rowBytes;

            mvRunFrameBufTasks(bmp);
        }
    }
}

 void
mvToggleFullScreen(mvViewport& viewport)
{
    auto viewportData = (mvViewportData*)viewport.platformSpecifics;

    static size_t storedWidth = 0;
    static size_t storedHeight = 0;
    static int    storedXPos = 0;
    static int    storedYPos = 0;

    GLFWmonitor *monitor = glfwGetPrimaryMonitor();
    const GLFWvidmode *mode = glfwGetVideoMode(monitor);
    int framerate = -1;
    if (GContext->viewport->vsync)
    {
            framerate = mode->refreshRate;
    }

    if(GContext->viewport->fullScreen)
    {
		glfwSetWindowMonitor(viewportData->handle, nullptr, storedXPos, storedYPos, storedWidth, storedHeight, framerate);
        GContext->viewport->fullScreen = false;
    }
    else
    {
        storedWidth = (size_t)GContext->viewport->actualWidth;
        storedHeight = (size_t)GContext->viewport->actualHeight;
        storedXPos = GContext->viewport->xpos;
        storedYPos = GContext->viewport->ypos;
        glfwSetWindowMonitor(viewportData->handle, monitor, 0, 0, mode->width, mode->height, framerate);
        GContext->viewport->fullScreen = true;
    }
}