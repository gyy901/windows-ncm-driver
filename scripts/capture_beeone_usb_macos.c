/* Read cached descriptors only: never open, seize, reset, or send USB requests. */
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/usb/IOUSBLib.h>
#include <stdio.h>
int main(void) {
    io_iterator_t iter = 0;
    kern_return_t kr = IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(kIOUSBDeviceClassName), &iter);
    if (kr != KERN_SUCCESS) return 2;
    io_service_t service; int found = 0;
    while ((service = IOIteratorNext(iter))) {
        IOCFPlugInInterface **plugin = NULL; IOUSBDeviceInterface **device = NULL; SInt32 score = 0;
        kr = IOCreatePlugInInterfaceForService(service, kIOUSBDeviceUserClientTypeID, kIOCFPlugInInterfaceID, &plugin, &score);
        IOObjectRelease(service);
        if (kr != KERN_SUCCESS || !plugin) continue;
        HRESULT result = (*plugin)->QueryInterface(plugin, CFUUIDGetUUIDBytes(kIOUSBDeviceInterfaceID), (LPVOID *)&device);
        (*plugin)->Release(plugin);
        if (result || !device) continue;
        UInt16 vendor=0, product=0, revision=0; UInt8 configs=0, cls=0, sub=0, protocol=0;
        (*device)->GetDeviceVendor(device,&vendor); (*device)->GetDeviceProduct(device,&product);
        if (vendor != 0x0525 || product != 0xa4a1) { (*device)->Release(device); continue; }
        (*device)->GetDeviceReleaseNumber(device,&revision); (*device)->GetNumberOfConfigurations(device,&configs);
        (*device)->GetDeviceClass(device,&cls); (*device)->GetDeviceSubClass(device,&sub); (*device)->GetDeviceProtocol(device,&protocol);
        fprintf(stderr,"BeeOne VID=%04x PID=%04x REV=%04x class=%02x/%02x/%02x configs=%u\n",vendor,product,revision,cls,sub,protocol,configs);
        for (UInt8 i=0;i<configs;++i) {
            IOUSBConfigurationDescriptorPtr desc=NULL;
            kr=(*device)->GetConfigurationDescriptorPtr(device,i,&desc);
            if (kr || !desc) { fprintf(stderr,"cached config descriptor error=0x%x\n",kr); continue; }
            unsigned length=CFSwapInt16LittleToHost(desc->wTotalLength);
            printf("{\"vid\":%u,\"pid\":%u,\"revision\":%u,\"device_class\":%u,\"device_subclass\":%u,\"device_protocol\":%u,\"configuration_count\":%u,\"configuration_hex\":\"",vendor,product,revision,cls,sub,protocol,configs);
            for (unsigned j=0;j<length;++j) printf("%02x",((unsigned char*)desc)[j]);
            puts("\"}"); found=1;
        }
        (*device)->Release(device);
    }
    IOObjectRelease(iter); return found?0:1;
}
