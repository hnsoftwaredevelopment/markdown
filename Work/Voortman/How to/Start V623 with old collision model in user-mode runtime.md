Link to original confluence page: [Edit - How to: Start V623 with old collision model in user-mode runtime - TwinCAT - Confluence](https://voortman.atlassian.net/wiki/spaces/TC/pages/edit-v2/2309128206)

This describes the steps to be taken when trying to start a V623 with an old collision model in user-mode runtime (TwinCAT OS).  
  
When you try to start it, the launcher will give the following error message:  
![](Untitled-1.png)

Error message:  
Cannot start because of the following errors:  
- The backup has no TwinCAT OS (x64) build of:  
CollisionModel. Retake the backup on a machine whose TwinCAT libraries ship that platform, or start this backup on the kernel-mode runtime.

1. Open the CurrentConfig.tszip in VS2022 or TcXaeShell.
	![672](Untitled-2.png)
    
2. Navigate tot the Module_obj1 under TcCOM Objects. Here you see the loaded version of the Collision model, in this case 4.3.1.0. When starting this with develop, this needs to be updated to the version Develop is using, in this case 4.6.0.0.
    
3. Click on Reload TMI/TMC to update the version  
    ![746](Untitled-3.png)
    Select the correct version by navigating to the correct folder.  
    
4. Next right click on the project folder (UpdatedIOConfiguration), and click Save as.. to save it as a .tszip.  
    You can navigate to the folder where the launcher opened the backup, and overwrite the CurrentConfig.tszip in that folder.  
	![755](Untitled-4.png)
5. Copy the collision model version with OS model into the customer backup folder.  
    ![754](Untitled-5.png)
    
    to :
    
    ![757](Untitled-6.png)

Without doing the last step, the VACAM Launcher will still give you the following message. Asking you to retake the backup.
![866](Untitled-7.png)